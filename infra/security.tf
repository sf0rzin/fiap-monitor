# SG WEB (EC2 Windows / IIS): HTTP/HTTPS público + RDP admin. NÃO alcança as salas.
resource "aws_security_group" "web" {
  name        = "${var.projeto}-sg-web"
  description = "Web IIS: HTTP/HTTPS publico + RDP admin"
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
    description = "RDP admin (restrinja via admin_cidr)"
    from_port   = 3389
    to_port     = 3389
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }
  egress {
    description = "Saida liberada"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.projeto}-sg-web" }
}

# SG RELAY/DB (EC2 Linux): Postgres só a partir do web + SSH admin. É o ÚNICO que alcança as salas.
resource "aws_security_group" "relay" {
  name        = "${var.projeto}-sg-relay"
  description = "Relay/DB: Postgres do web + SSH admin; alcanca as salas"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "Postgres a partir do web"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
  ingress {
    description     = "SQL Server a partir do web"
    from_port       = 1433
    to_port         = 1433
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
  ingress {
    description = "Admin SSH (restrinja via admin_cidr)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }
  egress {
    description = "Saida liberada (puxar imagens, alcancar salas)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.projeto}-sg-relay" }
}

# SG das SALAS — só aceita tráfego vindo do relay. Encoda "só o servidor alcança a sala".
resource "aws_security_group" "sala" {
  name        = "${var.projeto}-sg-sala"
  description = "PCs de sala: so aceitam do relay; sem ingress externo"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "Tudo, mas SO a partir do relay (sala 201 Linux) ou do controle (sala 202 Windows)"
    from_port       = 0
    to_port         = 0
    protocol        = "-1"
    security_groups = [aws_security_group.relay.id, aws_security_group.control.id]
  }
  egress {
    description = "Resposta dentro da VPC (sem internet)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr, var.salas_cidr]
  }
  tags = { Name = "${var.projeto}-sg-sala" }
}
