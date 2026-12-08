# Configuração do laboratório: fonte única do nome do cluster e da região.
# O Makefile e o scripts/doctor.sh leem estes valores daqui; não os repita em
# outro lugar. Para trocar o nome ou a região, rode 'make destroy' antes.
locals {
  cluster_name = "local-k8s"
  aws_region   = "us-east-1"
}
