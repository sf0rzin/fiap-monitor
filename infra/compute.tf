# Key pair gerada localmente; a chave privada fica em infra/ (gitignored) p/ RDP/SSH.
resource "tls_private_key" "main" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "main" {
  key_name   = "${var.projeto}-key"
  public_key = tls_private_key.main.public_key_openssh
}

resource "local_sensitive_file" "private_key" {
  content         = tls_private_key.main.private_key_pem
  filename        = "${path.module}/${var.projeto}-key.pem"
  file_permission = "0600"
}

# AMIs mais recentes (parâmetros públicos do SSM).
data "aws_ssm_parameter" "windows" {
  name = "/aws/service/ami-windows-latest/Windows_Server-2022-English-Full-Base"
}

data "aws_ssm_parameter" "linux" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# ---------- EC2 Linux: Postgres + relay (alcança as salas) + fake-PC ----------
resource "aws_instance" "db" {
  ami                    = data.aws_ssm_parameter.linux.value
  instance_type          = "t3.small"
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.relay.id]
  key_name               = aws_key_pair.main.key_name
  iam_instance_profile   = aws_iam_instance_profile.ec2.name

  user_data = templatefile("${path.module}/userdata/linux-bootstrap.sh", {
    bucket = aws_s3_bucket.artifacts.bucket
    region = var.aws_region
  })

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }
  tags = { Name = "${var.projeto}-db" }

  # garante que os SQLs já estão no S3 quando o boot rodar
  depends_on = [aws_s3_object.db_init, aws_s3_object.db_seed]
}

# ---------- EC2 Windows: IIS + app .NET Framework ----------
resource "aws_instance" "web" {
  ami                    = data.aws_ssm_parameter.windows.value
  instance_type          = "t3.small"
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.web.id]
  key_name               = aws_key_pair.main.key_name
  iam_instance_profile   = aws_iam_instance_profile.ec2.name
  get_password_data      = true

  user_data = templatefile("${path.module}/userdata/win-bootstrap.ps1", {
    db_private_ip = aws_instance.db.private_ip
    bucket        = aws_s3_bucket.artifacts.bucket
    region        = var.aws_region
  })

  root_block_device {
    volume_size = 50
    volume_type = "gp3"
  }
  tags = { Name = "${var.projeto}-web" }
}

resource "aws_eip" "web" {
  instance = aws_instance.web.id
  domain   = "vpc"
  tags     = { Name = "${var.projeto}-web-eip" }
}

# ---------- Fake-PC numa SALA isolada (prova de isolamento) ----------
# Só o relay alcança; sem IP público, subnet sem rota p/ internet. Responde HTTP simulando um PC.
resource "aws_instance" "sala_pc" {
  ami                    = data.aws_ssm_parameter.linux.value
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.sala["201"].id
  private_ip             = "10.3.21.101"
  vpc_security_group_ids = [aws_security_group.sala.id]
  key_name               = aws_key_pair.main.key_name

  # Subnet isolada (sem internet): HTTP server (prova de isolamento) + agente de health (posta pro back).
  user_data                   = templatefile("${path.module}/userdata/fakepc-bootstrap.sh", { web_private_ip = aws_instance.web.private_ip })
  user_data_replace_on_change = true

  tags       = { Name = "${var.projeto}-sala201-pc101", sala = "201" }
  depends_on = [aws_instance.web]
}
