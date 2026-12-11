output "eks_cluster_name" {
  description = "Nome do cluster EKS do ambiente AWS"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "Endpoint privado da API Kubernetes do ambiente AWS"
  value       = module.eks.cluster_endpoint
}
