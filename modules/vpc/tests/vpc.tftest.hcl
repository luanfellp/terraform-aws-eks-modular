mock_provider "aws" {}

variables {
  environment = "test"
}

run "creates_default_vpc_topology" {
  command = plan

  assert {
    condition     = aws_vpc.main.cidr_block == "10.0.0.0/16"
    error_message = "VPC CIDR should use the default 10.0.0.0/16 network."
  }

  assert {
    condition     = length(aws_subnet.public) == 2
    error_message = "The default topology should create two public subnets."
  }

  assert {
    condition     = length(aws_subnet.private) == 2
    error_message = "The default topology should create two private subnets."
  }

  assert {
    condition = alltrue([
      for subnet in aws_subnet.public :
      !subnet.map_public_ip_on_launch
    ])
    error_message = "Public subnets should not assign public IPs automatically."
  }

  assert {
    condition = (
      aws_subnet.public[0].availability_zone == "us-east-1a" &&
      aws_subnet.public[1].availability_zone == "us-east-1b"
    )
    error_message = "Public subnets should be distributed across the configured availability zones."
  }
}

run "supports_custom_three_az_topology" {
  command = plan

  variables {
    availability_zones = [
      "us-east-1a",
      "us-east-1b",
      "us-east-1c"
    ]

    public_subnets = [
      "10.0.1.0/24",
      "10.0.2.0/24",
      "10.0.3.0/24"
    ]

    private_subnets = [
      "10.0.11.0/24",
      "10.0.12.0/24",
      "10.0.13.0/24"
    ]
  }

  assert {
    condition     = length(aws_subnet.public) == 3
    error_message = "Three public subnet CIDRs should create three public subnets."
  }

  assert {
    condition     = length(aws_subnet.private) == 3
    error_message = "Three private subnet CIDRs should create three private subnets."
  }

  assert {
    condition     = aws_subnet.private[2].availability_zone == "us-east-1c"
    error_message = "The third private subnet should be created in us-east-1c."
  }
}

run "creates_single_nat_gateway_by_default" {
  command = apply

  assert {
    condition     = length(aws_nat_gateway.main) == 1 && length(aws_route.private_nat) == 1
    error_message = "The default topology should create one NAT gateway and one private default route."
  }

  assert {
    condition     = aws_route.private_nat[0].destination_cidr_block == "0.0.0.0/0"
    error_message = "Private subnets should have a default route through the NAT gateway."
  }
}

run "creates_one_nat_gateway_per_az" {
  command = apply

  variables {
    single_nat_gateway = false
  }

  assert {
    condition     = length(aws_nat_gateway.main) == 2 && length(aws_route_table.private) == 2
    error_message = "Each availability zone should get its own NAT gateway and route table."
  }

  assert {
    condition = alltrue([
      for i, association in aws_route_table_association.private :
      association.route_table_id == aws_route_table.private[i].id
    ])
    error_message = "Each private subnet should use the route table of its own availability zone."
  }
}

run "allows_disabling_nat_gateway" {
  command = plan

  variables {
    enable_nat_gateway = false
  }

  assert {
    condition     = length(aws_nat_gateway.main) == 0 && length(aws_eip.nat) == 0 && length(aws_route.private_nat) == 0
    error_message = "Disabling NAT should create no NAT gateway, EIP or default route."
  }
}

run "wraps_availability_zones_when_there_are_more_subnets" {
  command = plan

  variables {
    private_subnets = ["10.0.10.0/24", "10.0.20.0/24", "10.0.30.0/24"]
  }

  assert {
    condition     = aws_subnet.private[2].availability_zone == "us-east-1a"
    error_message = "Extra subnets should be distributed round-robin across availability zones."
  }
}

run "tags_subnets_with_the_cluster_name" {
  command = plan

  variables {
    cluster_name = "custom-cluster"
  }

  assert {
    condition = (
      aws_subnet.private[0].tags["kubernetes.io/cluster/custom-cluster"] == "shared" &&
      aws_subnet.public[0].tags["kubernetes.io/cluster/custom-cluster"] == "shared"
    )
    error_message = "Subnet tags should use the configured cluster name."
  }
}

run "rejects_private_az_without_local_nat" {
  command = plan

  variables {
    availability_zones = ["us-east-1a", "us-east-1b", "us-east-1c"]
    private_subnets    = ["10.0.10.0/24", "10.0.20.0/24", "10.0.30.0/24"]
    single_nat_gateway = false
  }

  expect_failures = [aws_vpc.main]
}
