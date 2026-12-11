module "eks" {
  source = "../../modules/eks"

  cluster_name       = var.cluster_name
  subnet_ids         = var.private_subnet_ids
  kubernetes_version = var.kubernetes_version
  desired_nodes      = var.node_group.desired
  min_nodes          = var.node_group.min
  max_nodes          = var.node_group.max
  instance_types     = var.node_group.instance_types

  endpoint_private_access = true
  endpoint_public_access  = false
}
