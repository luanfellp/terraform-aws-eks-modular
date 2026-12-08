output "tfstate_bucket" {
  description = "Nome do bucket de state. Copie para environments/aws/backend.hcl (campo bucket)."
  value       = aws_s3_bucket.tfstate.id
}

output "tfstate_region" {
  description = "Região do bucket de state. Copie para environments/aws/backend.hcl (campo region)."
  value       = var.aws_region
}
