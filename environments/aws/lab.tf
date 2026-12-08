# Configuração do ambiente AWS: fonte única do nome do cluster e da região.
# O Makefile e o scripts/doctor.sh leem estes valores daqui. Trocar o nome do
# cluster depois do primeiro apply recria o cluster: planeje antes.
locals {
  cluster_name = "eks-modular-dev"
  aws_region   = "us-east-1"
}
