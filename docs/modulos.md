# Referência dos módulos

## Módulo VPC

O módulo:

```text
modules/vpc
```

cria:

- VPC
- Internet Gateway
- public subnets
- private subnets
- public route table
- private route tables
- NAT Gateway e Elastic IP
- route table associations
- tags Kubernetes para descoberta de subnets

Exemplo:

```hcl
module "vpc" {
  source = "../../modules/vpc"

  environment        = "local"
  cluster_name       = "local-k8s"
  cidr_block         = "10.0.0.0/16"
  availability_zones = ["us-east-1a", "us-east-1b"]

  public_subnets = [
    "10.0.1.0/24",
    "10.0.2.0/24"
  ]

  private_subnets = [
    "10.0.10.0/24",
    "10.0.20.0/24"
  ]
}
```

---

## Módulo EKS

O módulo:

```text
modules/eks
```

cria:

- IAM Role do control plane
- Amazon EKS Cluster
- IAM Role dos nodes
- Managed Node Group
- policies IAM necessárias aos workers
- endpoint da API privado por padrão
- validação de CIDRs quando o endpoint público é habilitado
- logs do control plane habilitados por padrão

Exemplo:

```hcl
module "eks" {
  source = "../../modules/eks"

  cluster_name   = "local-k8s"
  subnet_ids     = module.vpc.private_subnet_ids
  desired_nodes  = 2
  min_nodes      = 1
  max_nodes      = 3
  instance_types = ["t3.medium"]

  endpoint_private_access = true
  endpoint_public_access  = false

  depends_on = [module.vpc]
}
```

Para permitir acesso público administrativo, informe explicitamente CIDRs restritos:

```hcl
endpoint_private_access = true
endpoint_public_access  = true
public_access_cidrs     = ["203.0.113.10/32"]
```

O módulo rejeita `0.0.0.0/0` e `::/0` no endpoint público. Os cinco tipos de logs do control plane são enviados ao CloudWatch por padrão e podem ser ajustados por `enabled_cluster_log_types`.
