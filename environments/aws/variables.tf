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

variable "cluster_name" {
  type        = string
  description = "Nome do cluster EKS e prefixo das roles IAM."
  default     = "eks-modular-dev"
}

variable "aws_region" {
  type        = string
  description = "Região AWS do cluster e da VPC."
  default     = "us-east-1"
}

variable "kubernetes_version" {
  type        = string
  description = "Versão minor do Kubernetes. null usa a versão padrão do EKS."
  default     = null
}

variable "cidr_block" {
  type        = string
  description = "CIDR IPv4 da VPC."
  default     = "10.10.0.0/16"
}

variable "public_subnets" {
  type        = list(string)
  description = "CIDRs públicos distribuídos entre as AZs na ordem informada."
  default     = ["10.10.1.0/24", "10.10.2.0/24"]
}

variable "private_subnets" {
  type        = list(string)
  description = "CIDRs privados usados pelo cluster e pelos nós."
  default     = ["10.10.10.0/24", "10.10.20.0/24"]
}

variable "availability_zones" {
  type        = list(string)
  description = "AZs da VPC. Por padrão, usa as zonas a e b da região."
  default     = null

  validation {
    condition = var.availability_zones == null ? true : (
      length(distinct(var.availability_zones)) == length(var.availability_zones) &&
      length(var.availability_zones) >= 2 &&
      alltrue([for az in var.availability_zones : startswith(az, var.aws_region)])
    )
    error_message = "Informe pelo menos duas AZs distintas da região escolhida."
  }
}

variable "nat_mode" {
  type        = string
  description = "Estratégia de saída das subnets privadas."
  default     = "single"

  validation {
    condition     = contains(["single", "per_az", "none"], var.nat_mode)
    error_message = "Use single, per_az ou none."
  }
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
