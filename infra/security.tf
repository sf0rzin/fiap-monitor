# Web security group: public HTTP/HTTPS and administrator RDP. It cannot reach the labs.
resource "aws_security_group" "web" {
  name        = "${var.projeto}-sg-web"
  description = "IIS web host: public HTTP/HTTPS and administrator RDP"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "Administrator RDP, restricted by admin_cidr"
    from_port   = 3389
    to_port     = 3389
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }
  egress {
    description = "Unrestricted outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.projeto}-sg-web" }
}

# Relay/database security group: database access from the web host and administrator SSH.
# This is the only Linux node that can reach the labs.
resource "aws_security_group" "relay" {
  name        = "${var.projeto}-sg-relay"
  description = "Relay and database: web database access, administrator SSH, and lab access"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "PostgreSQL from the web host"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
  ingress {
    description     = "SQL Server from the web host"
    from_port       = 1433
    to_port         = 1433
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
  ingress {
    description = "Administrator SSH, restricted by admin_cidr"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }
  egress {
    description = "Outbound access for images and lab connectivity"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.projeto}-sg-relay" }
}

# Lab security group: only the relay and control server can initiate traffic.
resource "aws_security_group" "sala" {
  name        = "${var.projeto}-sg-sala"
  description = "Lab PCs accept relay and control traffic only; no external ingress"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "All traffic from the Linux relay or Windows control server only"
    from_port       = 0
    to_port         = 0
    protocol        = "-1"
    security_groups = [aws_security_group.relay.id, aws_security_group.control.id]
  }
  egress {
    description = "Responses inside the VPC only; no internet route"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr, var.salas_cidr]
  }
  tags = { Name = "${var.projeto}-sg-sala" }
}
