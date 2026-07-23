# ============================================================================
# LAB 202 — HIGH-FIDELITY, AGENTLESS MODEL: 3 WINDOWS PCS (1 instructor + 2 students).
#
# A Windows control server is the only node that can reach the lab. Its .NET worker:
#   - reads PC health through native WinRM/CIM with no installed agent;
#   - shuts down PCs through WinRM, stopping the operating system and instance;
#   - starts PCs through the AWS StartInstances API, faithfully modeling WoL because
#     AWS does not forward layer-2 magic packets between EC2 instances.
#
# Lab 201 remains unchanged as a Linux fallback environment.
# ============================================================================

# ---------- Local PC administrator password (demo: workgroup; production: AD/gMSA) ----------
resource "random_password" "win_pc_admin" {
  length  = 20
  special = false # Alphanumeric values avoid WinRM/CIM escaping issues.
}

resource "aws_ssm_parameter" "win_pc_admin_pw" {
  name  = "/${var.projeto}/winpc-admin-pw"
  type  = "SecureString"
  value = random_password.win_pc_admin.result
  tags  = { Name = "${var.projeto}-winpc-admin-pw" }
}

# ---------- Control server security group ----------
# No public inbound traffic except administrator RDP. Outbound access reaches the app, lab, and AWS API.
resource "aws_security_group" "control" {
  name        = "${var.projeto}-sg-control"
  description = "Control server: lab WinRM, web HTTP, and AWS API access; the only node that reaches lab 202"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Administrator RDP, restricted by admin_cidr"
    from_port   = 3389
    to_port     = 3389
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }
  egress {
    description = "Outbound access to the lab, web host, and AWS API"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.projeto}-sg-control" }
}

# ---------- Control IAM: SSM, S3 reads, tag-scoped power actions, and password access ----------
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
        Resource = "*" # DescribeInstances does not support resource-level permissions.
      },
      {
        # Start and stop only instances tagged controlavel=true.
        # The control server cannot operate on the web, database, or control instances.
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

# ---------- Windows control server ----------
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

# ---------- Three Windows PCs in lab 202 (10.3.LAB.MACHINE) ----------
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
    controlavel = "true" # IAM power actions are scoped by this tag.
  }
}

# ---------- Windows scenario outputs ----------
output "control_instance_id" {
  value = aws_instance.control.id
}

output "control_public_ip" {
  description = "Public IP of the control server for administrator RDP"
  value       = aws_instance.control.public_ip
}

output "sala202_pc_ids" {
  description = "Role-to-instance-ID map for the Windows PCs in lab 202"
  value       = { for k, v in aws_instance.sala202_pc : k => v.id }
}

output "sala202_pc_ips" {
  description = "Role-to-private-IP map for the Windows PCs in lab 202"
  value       = { for k, v in aws_instance.sala202_pc : k => v.private_ip }
}
