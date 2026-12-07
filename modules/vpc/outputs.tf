output "vpc_id" {
  description = "ID da VPC gerada"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs das subnets públicas"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs das subnets privadas"
  value       = aws_subnet.private[*].id

  # Quem consome as subnets privadas só começa depois que a saída de rede existe.
  depends_on = [aws_route.private_nat, aws_route_table_association.private]
}
