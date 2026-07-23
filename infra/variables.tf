variable "aws_region" {
  type    = string
  default = "sa-east-1"
}

variable "aws_profile" {
  type    = string
  default = "fiap-hackathon"
}

variable "projeto" {
  type    = string
  default = "monitoria-fiap"
}

variable "vpc_cidr" {
  type        = string
  default     = "10.0.0.0/16"
  description = "Primary VPC block for the relay, backend, and web host."
}

variable "salas_cidr" {
  type        = string
  default     = "10.3.0.0/16"
  description = "Secondary VPC block for labs, mirroring FIAP's physical 10.3.x addressing scheme."
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "admin_cidr" {
  type        = string
  default     = "0.0.0.0/0"
  description = "CIDR allowed for SSH and RDP. Replace it with your public IP/32 outside the demo."
}

variable "alert_email" {
  type        = string
  default     = "axonogenesis@proton.me"
  description = "Email address for AWS Budgets alerts."
}

variable "salas" {
  description = "Demo lab map: number -> { floor, CIDR, instructor IP, student count }."
  type = map(object({
    andar        = number
    cidr         = string
    ip_professor = string
    n_alunos     = number
  }))
  default = {
    "201" = { andar = 2, cidr = "10.3.21.0/24", ip_professor = "10.3.21.100", n_alunos = 3 }
    "202" = { andar = 2, cidr = "10.3.22.0/24", ip_professor = "10.3.22.100", n_alunos = 2 }
  }
}
