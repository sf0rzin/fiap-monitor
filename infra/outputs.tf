output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_id" {
  value = aws_subnet.public.id
}

output "sala_subnet_ids" {
  description = "Lab number to subnet ID map"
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
  description = "Public EIP of the Windows IIS instance"
  value       = aws_eip.web.public_ip
}

output "web_url" {
  description = "Public application URL"
  value       = "http://${aws_eip.web.public_ip}/"
}

output "web_instance_id" {
  value = aws_instance.web.id
}

output "db_private_ip" {
  description = "Private IP of the Linux database and relay instance"
  value       = aws_instance.db.private_ip
}

output "db_instance_id" {
  value = aws_instance.db.id
}

output "sala_pc_private_ip" {
  description = "Private IP of the isolated demo PC, reachable only by the relay"
  value       = aws_instance.sala_pc.private_ip
}

output "artifacts_bucket" {
  value = aws_s3_bucket.artifacts.bucket
}

output "ssh_key_path" {
  description = "Private key path for Linux SSH and Windows RDP password decryption"
  value       = local_sensitive_file.private_key.filename
}

output "windows_password_data" {
  description = "Encrypted Windows administrator password; decrypt it with the private key"
  value       = aws_instance.web.password_data
  sensitive   = true
}
