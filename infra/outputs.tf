output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_id" {
  value = aws_subnet.public.id
}

output "sala_subnet_ids" {
  description = "numero da sala -> id da subnet"
  value       = { for k, s in aws_subnet.sala : k => s.id }
}

output "sg_relay_id" {
  value = aws_security_group.relay.id
}

output "sg_sala_id" {
  value = aws_security_group.sala.id
}
