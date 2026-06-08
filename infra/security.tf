# SG do relay/back — o ÚNICO que alcança as salas.
resource "aws_security_group" "relay" {
  name        = "${var.projeto}-sg-relay"
  description = "Relay/back: web (atras do CloudFront) + admin; alcanca as salas"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP (atras do CloudFront)"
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
    description = "Admin SSH/RDP (restrinja via admin_cidr)"
    from_port   = 22
    to_port     = 22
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

  tags = { Name = "${var.projeto}-sg-relay" }
}

# SG das salas — só aceita tráfego vindo do relay. Encoda "só o servidor alcança a sala".
resource "aws_security_group" "sala" {
  name        = "${var.projeto}-sg-sala"
  description = "PCs de sala: so aceitam do relay; sem ingress externo"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "Tudo, mas SO a partir do relay"
    from_port       = 0
    to_port         = 0
    protocol        = "-1"
    security_groups = [aws_security_group.relay.id]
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
