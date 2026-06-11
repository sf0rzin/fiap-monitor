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
  description = "Bloco primário da VPC (infra: relay/back, web)."
}

variable "salas_cidr" {
  type        = string
  default     = "10.3.0.0/16"
  description = "Bloco secundário da VPC para as salas — espelha o endereçamento real 10.3.x da FIAP."
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "admin_cidr" {
  type        = string
  default     = "0.0.0.0/0"
  description = "CIDR liberado para SSH/RDP no relay. Em uso real, troque pelo seu IP/32."
}

variable "alert_email" {
  type        = string
  default     = "axonogenesis@proton.me"
  description = "E-mail para alertas de orçamento (AWS Budgets)."
}

variable "salas" {
  description = "Mapa de salas da demo: numero -> { andar, cidr, ip_professor, n_alunos }."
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
