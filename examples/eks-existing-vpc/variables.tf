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
  description = "Nome do ambiente usado nas tags."
  default     = "dev"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,15}$", var.environment))
    error_message = "environment deve ter de 2 a 16 caracteres: minúsculas, números e hífen, começando por letra."
  }
}

variable "cluster_name" {
  type        = string
  description = "Nome do cluster EKS e prefixo das roles IAM."
  default     = "eks-existing-dev"
}

variable "aws_region" {
  type        = string
  description = "Região da VPC existente."
  default     = "us-east-1"
}

variable "kubernetes_version" {
  type        = string
  description = "Versão minor do Kubernetes. null usa a versão padrão do EKS."
  default     = null
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "IDs de subnets privadas da mesma VPC, distribuídas em pelo menos duas AZs."
}

variable "node_group" {
  description = "Tipos de instância e escala do Managed Node Group."
  type = object({
    instance_types = optional(list(string), ["t3.medium"])
    min            = optional(number, 1)
    desired        = optional(number, 2)
    max            = optional(number, 3)
  })
  default  = {}
  nullable = false
}
