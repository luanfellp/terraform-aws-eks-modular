# EKS modular na AWS com Terraform

Provisione um cluster EKS com Managed Node Group em uma VPC nova ou existente. Os módulos de VPC e EKS também alimentam um laboratório local com MiniStack e K3s.

## Por onde começar

| Objetivo | O que preparar | Guia |
|---|---|---|
| Criar VPC e EKS juntos | Conta e região AWS, CIDRs, estratégia de NAT e configuração dos workers | [Configurar a infraestrutura AWS](docs/aws.md) |
| Criar EKS na minha VPC | Conta e região AWS e IDs das subnets privadas existentes em duas ou mais AZs | [Usar uma VPC existente](examples/eks-existing-vpc/README.md) |
| Experimentar na minha máquina | Docker, Terraform, Make e kubectl | [Executar o laboratório local](docs/laboratorio-local.md) |

Nos dois caminhos AWS, o `terraform.tfvars` define o cluster e o `backend.hcl` identifica o bucket, a região do bucket e a chave do state. Use uma chave exclusiva por implantação independente. O perfil com VPC nova mantém a chave padrão das instalações existentes.

## Arquitetura

```mermaid
flowchart TD
    A["VPC nova"] --> V["Módulo VPC"]
    V --> S["Subnets privadas"]
    B["VPC existente"] --> I["IDs das subnets privadas"]
    S --> E["Módulo EKS"]
    I --> E
    E --> C["Cluster com API privada"]
    E --> N["Managed Node Group"]
```

O módulo VPC configura subnets públicas e privadas, rotas e NAT. O módulo EKS recebe os IDs das subnets e configura o cluster, os nós e suas roles IAM. [Referência dos módulos](docs/modulos.md)

## O que o CI valida

- Formatação, lint, análise de segurança e testes Terraform com provider AWS mockado, incluindo os planos dos dois caminhos AWS.
- Provisionamento do laboratório MiniStack/K3s, rollout do NGINX, resposta HTTP 200 pelo Service e remoção dos recursos.

A validação em uma conta AWS real continua pendente. [Execuções do CI](https://github.com/luanfellp/terraform-aws-eks-modular/actions/workflows/terraform-ci.yml) · [Detalhes dos testes](docs/validacao.md)
