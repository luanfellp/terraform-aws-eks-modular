mock_provider "aws" {}

variables {
  allowed_account_ids = ["123456789012"]
}

run "builds_the_aws_environment" {
  command = plan

  assert {
    condition     = output.eks_cluster_name == "eks-modular-dev"
    error_message = "O cluster deve usar o nome definido em lab.tf."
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
