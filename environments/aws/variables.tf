variable "allowed_account_ids" {
  type        = list(string)
  description = "IDs da conta AWS aceitos por este ambiente. O provider recusa qualquer outra conta."

  validation {
    condition     = length(var.allowed_account_ids) > 0 && alltrue([for id in var.allowed_account_ids : can(regex("^[0-9]{12}$", id))])
    error_message = "allowed_account_ids deve ter pelo menos um ID de conta AWS de 12 dígitos."
  }
}

variable "environment" {
  type        = string
  description = "Nome do ambiente, usado nas tags e nos nomes da VPC."
  default     = "dev"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,15}$", var.environment))
    error_message = "environment deve ter de 2 a 16 caracteres: minúsculas, números e hífen, começando por letra."
  }
}
