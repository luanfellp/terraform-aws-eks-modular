module "vpc" {
  source = "../../modules/vpc"

  environment        = var.environment
  cluster_name       = var.cluster_name
  cidr_block         = var.cidr_block
  availability_zones = coalesce(var.availability_zones, ["${var.aws_region}a", "${var.aws_region}b"])
  public_subnets     = var.public_subnets
  private_subnets    = var.private_subnets

  enable_nat_gateway = var.nat_mode != "none"
  single_nat_gateway = var.nat_mode == "single"
}

module "eks" {
  source = "../../modules/eks"

  cluster_name       = var.cluster_name
  subnet_ids         = module.vpc.private_subnet_ids
  kubernetes_version = var.kubernetes_version
  desired_nodes      = var.node_group.desired
  min_nodes          = var.node_group.min
  max_nodes          = var.node_group.max
  instance_types     = var.node_group.instance_types

  # API privada: sem acesso público. O acesso a partir de fora vem no passo 3.
  endpoint_private_access = true
  endpoint_public_access  = false

  depends_on = [module.vpc]
}
