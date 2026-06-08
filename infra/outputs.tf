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

output "sg_web_id" {
  value = aws_security_group.web.id
}

output "sg_relay_id" {
  value = aws_security_group.relay.id
}

output "sg_sala_id" {
  value = aws_security_group.sala.id
}

# ---------- Compute ----------
output "web_public_ip" {
  description = "IP publico (EIP) da EC2 Windows/IIS"
  value       = aws_eip.web.public_ip
}

output "web_url" {
  description = "URL publica do app"
  value       = "http://${aws_eip.web.public_ip}/"
}

output "web_instance_id" {
  value = aws_instance.web.id
}

output "db_private_ip" {
  description = "IP privado da EC2 Linux (Postgres/relay)"
  value       = aws_instance.db.private_ip
}

output "db_instance_id" {
  value = aws_instance.db.id
}

output "sala_pc_private_ip" {
  description = "IP do fake-PC na sala isolada (so o relay alcanca)"
  value       = aws_instance.sala_pc.private_ip
}

output "artifacts_bucket" {
  value = aws_s3_bucket.artifacts.bucket
}

output "ssh_key_path" {
  description = "Chave privada p/ SSH (Linux) / decriptar senha RDP (Windows)"
  value       = local_sensitive_file.private_key.filename
}

output "windows_password_data" {
  description = "Senha do Administrator (cifrada; decripte com a chave privada)"
  value       = aws_instance.web.password_data
  sensitive   = true
}
