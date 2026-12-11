mock_provider "aws" {}

variables {
  allowed_account_ids = ["123456789012"]
}

run "builds_the_aws_environment" {
  command = plan

  assert {
    condition     = output.eks_cluster_name == "eks-modular-dev"
    error_message = "O cluster deve preservar o nome padrão."
  }

  assert {
    condition = (
      length(module.vpc.public_subnet_ids) == 2 &&
      length(module.vpc.private_subnet_ids) == 2 &&
      length(module.vpc.nat_gateway_ids) == 1
    )
    error_message = "Quantidade inesperada de subnets ou NAT Gateways."
  }

  assert {
    condition = (
      one(module.eks.node_group_configuration.instance_types) == "t3.medium" &&
      module.eks.node_group_configuration.scaling.min_size == 1 &&
      module.eks.node_group_configuration.scaling.desired_size == 2 &&
      module.eks.node_group_configuration.scaling.max_size == 3
    )
    error_message = "A configuração planejada dos workers diverge do perfil."
  }
}

run "rejects_malformed_account_id" {
  command = plan

  variables {
    allowed_account_ids = ["1234"]
  }

  expect_failures = [
    var.allowed_account_ids,
  ]
}

run "rejects_empty_account_list" {
  command = plan

  variables {
    allowed_account_ids = []
  }

  expect_failures = [
    var.allowed_account_ids,
  ]
}

run "rejects_invalid_environment_name" {
  command = plan

  variables {
    environment = "Prod_1"
  }

  expect_failures = [
    var.environment,
  ]
}

run "plans_three_az_profile" {
  command = plan

  variables {
    cluster_name       = "analytics"
    aws_region         = "us-west-2"
    kubernetes_version = "1.33"
    cidr_block         = "10.42.0.0/16"
    availability_zones = ["us-west-2a", "us-west-2b", "us-west-2c"]
    public_subnets     = ["10.42.1.0/24", "10.42.2.0/24", "10.42.3.0/24"]
    private_subnets    = ["10.42.10.0/24", "10.42.20.0/24", "10.42.30.0/24"]
    nat_mode           = "per_az"
    node_group = {
      instance_types = ["m6i.large"]
      min            = 2
      desired        = 3
      max            = 6
    }
  }

  assert {
    condition     = output.eks_cluster_name == "analytics"
    error_message = "O perfil deve definir o nome do cluster."
  }

  assert {
    condition = (
      length(module.vpc.public_subnet_ids) == 3 &&
      length(module.vpc.private_subnet_ids) == 3 &&
      length(module.vpc.nat_gateway_ids) == 3
    )
    error_message = "Quantidade inesperada de subnets ou NAT Gateways."
  }

  assert {
    condition = (
      one(module.eks.node_group_configuration.instance_types) == "m6i.large" &&
      module.eks.node_group_configuration.scaling.min_size == 2 &&
      module.eks.node_group_configuration.scaling.desired_size == 3 &&
      module.eks.node_group_configuration.scaling.max_size == 6
    )
    error_message = "A configuração planejada dos workers diverge do perfil."
  }
}
