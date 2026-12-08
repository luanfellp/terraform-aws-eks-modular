# State remoto no S3, com lock nativo (use_lockfile, Terraform 1.10+; sem DynamoDB).
# Bucket e região ficam em backend.hcl (ignorado pelo git). Copie backend.hcl.example
# e preencha com o bucket criado pelo bootstrap/. Depois: make init ENV_DIR=environments/aws
terraform {
  backend "s3" {
    key          = "eks-modular/dev/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
