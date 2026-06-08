provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile

  default_tags {
    tags = {
      projeto    = "monitoria-fiap"
      ambiente   = "hackathon"
      gerenciado = "terraform"
    }
  }
}
