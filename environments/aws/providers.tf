provider "aws" {
  region = local.aws_region

  # Impede aplicar numa conta diferente da esperada.
  allowed_account_ids = var.allowed_account_ids

  default_tags {
    tags = {
      Project     = "eks-modular"
      Environment = var.environment
      ManagedBy   = "terraform"
      Repository  = "terraform-aws-eks-modular"
    }
  }
}
