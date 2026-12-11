output "cluster_name" {
  description = "Nome do cluster EKS"
  value       = aws_eks_cluster.main.name
}

output "cluster_endpoint" {
  description = "Endpoint da API do cluster Kubernetes"
  value       = aws_eks_cluster.main.endpoint
}

output "cluster_arn" {
  description = "ARN do cluster EKS"
  value       = aws_eks_cluster.main.arn
}

output "node_group_configuration" {
  description = "Tipos de instância e escala configurados no Managed Node Group."
  value = {
    instance_types = aws_eks_node_group.main.instance_types
    scaling        = aws_eks_node_group.main.scaling_config[0]
  }
}

output "cluster_subnet_ids" {
  description = "IDs das subnets configuradas no control plane do cluster."
  value       = aws_eks_cluster.main.vpc_config[0].subnet_ids
}
