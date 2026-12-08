variable "aws_region" {
  type        = string
  description = "Região do bucket de state. Deve ser a mesma do backend de environments/aws."
  default     = "us-east-1"

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]+$", var.aws_region))
    error_message = "aws_region deve ser uma região AWS, por exemplo us-east-1."
  }
}

variable "allowed_account_ids" {
  type        = list(string)
  description = "IDs da conta AWS onde o bucket de state será criado."

  validation {
    condition     = length(var.allowed_account_ids) > 0 && alltrue([for id in var.allowed_account_ids : can(regex("^[0-9]{12}$", id))])
    error_message = "allowed_account_ids deve ter pelo menos um ID de conta AWS de 12 dígitos."
  }
}
