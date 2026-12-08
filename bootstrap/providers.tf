provider "aws" {
  region = var.aws_region

  allowed_account_ids = var.allowed_account_ids

  default_tags {
    tags = {
      Project    = "eks-modular"
      Component  = "tfstate-bootstrap"
      ManagedBy  = "terraform"
      Repository = "terraform-aws-eks-modular"
    }
  }
}
