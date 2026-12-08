module "vpc" {
  source = "../../modules/vpc"

  environment        = var.environment
  cluster_name       = local.cluster_name
  cidr_block         = "10.10.0.0/16"
  availability_zones = ["${local.aws_region}a", "${local.aws_region}b"]
  public_subnets     = ["10.10.1.0/24", "10.10.2.0/24"]
  private_subnets    = ["10.10.10.0/24", "10.10.20.0/24"]

  # Um NAT Gateway só (custo menor). Para alta disponibilidade, use single_nat_gateway = false.
  single_nat_gateway = true
}

module "eks" {
  source = "../../modules/eks"

  cluster_name   = local.cluster_name
  subnet_ids     = module.vpc.private_subnet_ids
  desired_nodes  = 2
  min_nodes      = 1
  max_nodes      = 3
  instance_types = ["t3.medium"]

  # API privada: sem acesso público. O acesso a partir de fora vem no passo 3.
  endpoint_private_access = true
  endpoint_public_access  = false

  depends_on = [module.vpc]
}
