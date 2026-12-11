mock_provider "aws" {}

variables {
  allowed_account_ids = ["123456789012"]
  cluster_name        = "existing-network-test"
  private_subnet_ids  = ["subnet-0123456789abcdef0", "subnet-0fedcba9876543210"]
}

run "plans_eks_on_supplied_subnets" {
  command = plan

  assert {
    condition     = output.eks_cluster_name == "existing-network-test"
    error_message = "O plano deve criar o cluster com o nome fornecido."
  }

  assert {
    condition     = toset(module.eks.cluster_subnet_ids) == toset(var.private_subnet_ids)
    error_message = "O cluster deve usar exatamente as subnets fornecidas pelo operador."
  }
}
