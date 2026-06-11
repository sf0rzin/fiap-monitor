# ============================================================================
# SALA 202 — RÉPLICA FIEL: 3 PCs WINDOWS (1 prof + 2 alunos), AGENTLESS.
#
# Um SERVIDOR DE CONTROLE Windows (único nó que alcança a sala) roda o .NET
# worker, que:
#   - lê SAÚDE de cada PC via WinRM/CIM nativo (nada instalado nos PCs);
#   - DESLIGA via WinRM (shutdown real do SO -> instância para);
#   - LIGA via API de energia da AWS (StartInstances) — simula o WoL fielmente,
#     já que a AWS não propaga magic packet (sem L2/broadcast entre EC2s).
#
# Aditivo: NÃO toca na sala 201 (Linux) — fica de rede de segurança.
# ============================================================================

# ---------- Senha de admin local dos PCs (DEMO: workgroup; PROD: AD/gMSA) ----------
resource "random_password" "win_pc_admin" {
  length  = 20
  special = false # alfanumérico: zero dor de escaping no WinRM/CIM
}

resource "aws_ssm_parameter" "win_pc_admin_pw" {
  name  = "/${var.projeto}/winpc-admin-pw"
  type  = "SecureString"
  value = random_password.win_pc_admin.result
  tags  = { Name = "${var.projeto}-winpc-admin-pw" }
}

# ---------- SG do servidor de controle ----------
# Sem inbound da internet (só RDP admin). Egress liberado: alcança web/db, a sala e a API AWS.
resource "aws_security_group" "control" {
  name        = "${var.projeto}-sg-control"
  description = "Servidor de controle: WinRM na sala, HTTP no web, API AWS. So o controle alcanca a sala 202."
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "RDP admin (restrinja via admin_cidr)"
    from_port   = 3389
    to_port     = 3389
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }
  egress {
    description = "Saida liberada (sala, web, API AWS)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.projeto}-sg-control" }
}

# ---------- IAM do controle: SSM + leitura S3 + START/STOP escopado por TAG + ler a senha ----------
resource "aws_iam_role" "control" {
  name = "${var.projeto}-control-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
  tags = { Name = "${var.projeto}-control-role" }
}

resource "aws_iam_role_policy_attachment" "control_ssm" {
  role       = aws_iam_role.control.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "control_inline" {
  name = "${var.projeto}-control-inline"
  role = aws_iam_role.control.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "S3ReadArtifacts"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:ListBucket"]
        Resource = [aws_s3_bucket.artifacts.arn, "${aws_s3_bucket.artifacts.arn}/*"]
      },
      {
        Sid      = "DescribeParaMapearIpInstancia"
        Effect   = "Allow"
        Action   = ["ec2:DescribeInstances"]
        Resource = "*" # Describe não aceita escopo por recurso
      },
      {
        # LIGAR/DESLIGAR só nas instâncias marcadas controlavel=true (os PCs da sala).
        # Least-privilege real: o controle não pode tocar web/db/control.
        Sid      = "PowerSomenteNosPCsDeSala"
        Effect   = "Allow"
        Action   = ["ec2:StartInstances", "ec2:StopInstances"]
        Resource = "*"
        Condition = {
          StringEquals = { "ec2:ResourceTag/controlavel" = "true" }
        }
      },
      {
        Sid      = "LerSenhaAdminDosPCs"
        Effect   = "Allow"
        Action   = ["ssm:GetParameter"]
        Resource = aws_ssm_parameter.win_pc_admin_pw.arn
      }
    ]
  })
}

resource "aws_iam_instance_profile" "control" {
  name = "${var.projeto}-control-profile"
  role = aws_iam_role.control.name
}

# ---------- Servidor de controle (Windows) ----------
resource "aws_instance" "control" {
  ami                    = data.aws_ssm_parameter.windows.value
  instance_type          = "t3.small"
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.control.id]
  key_name               = aws_key_pair.main.key_name
  iam_instance_profile   = aws_iam_instance_profile.control.name
  get_password_data      = true

  user_data                   = templatefile("${path.module}/userdata/win-control-bootstrap.ps1", {})
  user_data_replace_on_change = true

  root_block_device {
    volume_size = 50
    volume_type = "gp3"
  }
  tags = { Name = "${var.projeto}-control" }
}

# ---------- Os 3 PCs Windows da sala 202 (10.3.SALA.MAQUINA) ----------
locals {
  sala202_pcs = {
    "prof"  = { ip = "10.3.22.100", hostname = "PROF-202", papel = "professor" }
    "aln01" = { ip = "10.3.22.101", hostname = "ALN-202-01", papel = "aluno" }
    "aln02" = { ip = "10.3.22.102", hostname = "ALN-202-02", papel = "aluno" }
  }
}

resource "aws_instance" "sala202_pc" {
  for_each               = local.sala202_pcs
  ami                    = data.aws_ssm_parameter.windows.value
  instance_type          = "t3.medium"
  subnet_id              = aws_subnet.sala["202"].id
  private_ip             = each.value.ip
  vpc_security_group_ids = [aws_security_group.sala.id]
  key_name               = aws_key_pair.main.key_name

  user_data = templatefile("${path.module}/userdata/win-pc-bootstrap.ps1", {
    admin_password = random_password.win_pc_admin.result
    hostname       = each.value.hostname
  })
  user_data_replace_on_change = true

  tags = {
    Name        = "${var.projeto}-sala202-${each.key}"
    sala        = "202"
    papel       = each.value.papel
    controlavel = "true" # a IAM de start/stop é escopada por esta tag
  }
}

# ---------- Outputs do cenário Windows ----------
output "control_instance_id" {
  value = aws_instance.control.id
}

output "control_public_ip" {
  description = "IP público do servidor de controle (RDP admin)"
  value       = aws_instance.control.public_ip
}

output "sala202_pc_ids" {
  description = "papel -> instance-id dos PCs Windows da sala 202"
  value       = { for k, v in aws_instance.sala202_pc : k => v.id }
}

output "sala202_pc_ips" {
  description = "papel -> IP privado dos PCs Windows da sala 202"
  value       = { for k, v in aws_instance.sala202_pc : k => v.private_ip }
}
