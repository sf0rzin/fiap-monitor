# VPC with a secondary 10.3.x block that mirrors the physical lab addressing scheme.
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "${var.projeto}-vpc" }
}

resource "aws_vpc_ipv4_cidr_block_association" "salas" {
  vpc_id     = aws_vpc.main.id
  cidr_block = var.salas_cidr
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.projeto}-igw" }
}

data "aws_availability_zones" "available" {
  state = "available"
}

# ---------- Public subnet: relay/backend and web ----------
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags                    = { Name = "${var.projeto}-public", tipo = "publica" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "${var.projeto}-rt-public" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# ---------- Private, isolated lab subnets with no 0.0.0.0/0 route ----------
resource "aws_subnet" "sala" {
  for_each          = var.salas
  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.cidr
  availability_zone = data.aws_availability_zones.available.names[0]
  tags = {
    Name  = "${var.projeto}-sala-${each.key}"
    tipo  = "sala"
    sala  = each.key
    andar = tostring(each.value.andar)
  }
  depends_on = [aws_vpc_ipv4_cidr_block_association.salas]
}

# Lab route table: the implicit local route only. No internet route preserves isolation.
resource "aws_route_table" "sala" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.projeto}-rt-sala" }
}

resource "aws_route_table_association" "sala" {
  for_each       = aws_subnet.sala
  subnet_id      = each.value.id
  route_table_id = aws_route_table.sala.id
}
