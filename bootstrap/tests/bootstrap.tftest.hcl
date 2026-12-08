mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
}

variables {
  allowed_account_ids = ["123456789012"]
}

run "plans_a_private_versioned_bucket" {
  command = plan

  assert {
    condition     = aws_s3_bucket.tfstate.bucket == "eks-modular-tfstate-123456789012-us-east-1"
    error_message = "O bucket deve incluir o ID da conta e a região."
  }

  assert {
    condition     = aws_s3_bucket_versioning.tfstate.versioning_configuration[0].status == "Enabled"
    error_message = "Versionamento do bucket de state deve estar ligado."
  }

  assert {
    condition     = aws_s3_bucket_public_access_block.tfstate.restrict_public_buckets == true
    error_message = "Acesso público ao bucket de state deve ser bloqueado."
  }
}

run "rejects_malformed_account_id" {
  command = plan

  variables {
    allowed_account_ids = ["abc"]
  }

  expect_failures = [
    var.allowed_account_ids,
  ]
}

run "rejects_invalid_region" {
  command = plan

  variables {
    aws_region = "virginia"
  }

  expect_failures = [
    var.aws_region,
  ]
}
