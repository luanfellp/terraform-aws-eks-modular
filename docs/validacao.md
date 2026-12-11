# Validação e segurança

## Estratégia de validação

O projeto utiliza diferentes camadas de validação:

```text
                    Terraform Modules
                   /                 \
                VPC                   EKS
                 |                     |
                 +----------+----------+
                            |
               Terraform Native Tests
                 Mocked AWS Provider
                            |
                 No AWS provisioning
                            |
               +------------+------------+
               |                         |
        MiniStack / K3s             GitHub Actions
        Local integration              CI
```

A abordagem permite validar diferentes aspectos da infraestrutura:

- **Terraform native tests** validam a lógica dos módulos sem provisionar recursos.
- **MiniStack** simula APIs AWS utilizadas pelo ambiente local.
- **K3s** fornece um cluster Kubernetes local para validação de workloads.
- **TFLint** executa análise estática do Terraform.
- **Trivy** executa análise de segurança da infraestrutura e manifests Kubernetes.
- **GitHub Actions** executa as validações automaticamente em pushes e Pull Requests.

## Testes nativos do Terraform

Os módulos VPC e EKS possuem testes nativos do Terraform utilizando providers mockados.

Isso permite validar a lógica da infraestrutura sem:

- utilizar credenciais AWS
- acessar uma conta AWS
- criar VPCs reais
- criar clusters EKS reais
- criar instâncias EC2
- gerar custos de provisionamento

Execute todos os testes de módulos com:

```bash
make test-unit
```

O fluxo executado é equivalente a:

```bash
terraform -chdir=modules/vpc init \
  -backend=false \
  -input=false \
  -lockfile=readonly

terraform -chdir=modules/vpc test

terraform -chdir=modules/eks init \
  -backend=false \
  -input=false \
  -lockfile=readonly

terraform -chdir=modules/eks test
```

Os testes utilizam:

```hcl
mock_provider "aws" {}
```

e executam planos Terraform para validar os recursos e valores produzidos pelos módulos.

### Testes do módulo VPC

O módulo VPC possui testes para:

- criação da topologia padrão
- criação de duas subnets públicas
- criação de duas subnets privadas
- distribuição das subnets entre Availability Zones
- ausência de IP público automático nas subnets públicas
- topologia customizada com três Availability Zones
- topologia customizada com três subnets públicas
- topologia customizada com três subnets privadas
- NAT Gateway único por padrão, um por AZ ou desativado
- mais subnets do que Availability Zones
- tags das subnets com o nome do cluster



### Testes do módulo EKS

O módulo EKS possui testes para:

- nome do cluster
- utilização das subnets configuradas
- nome do Managed Node Group
- quantidade padrão de nodes
- valores `min`, `desired` e `max`
- configuração customizada de scaling
- tipos de instância customizados
- policy `AmazonEKSClusterPolicy`
- policy `AmazonEKSWorkerNodePolicy`
- policy `AmazonEKS_CNI_Policy`
- policy `AmazonEC2ContainerRegistryReadOnly`
- endpoint público restrito e rejeição de acesso irrestrito
- rejeição de escala inválida e de nome de cluster longo demais



Essa camada de testes permite evoluir os módulos gradualmente e validar alterações de infraestrutura antes de qualquer provisionamento real.

---

## CI com GitHub Actions

O workflow:

```text
.github/workflows/terraform-ci.yml
```

é executado em pushes e Pull Requests direcionados para `main`.

A pipeline executa:

```text
terraform fmt -check -recursive
        |
        v
shellcheck scripts/*.sh
        |
        v
tflint --init && tflint --recursive
        |
        v
trivy config . (HIGH/CRITICAL, .trivyignore)
        |
        v
make validate-all
        |
        +--> local, aws, bootstrap, eks-existing-vpc
        |
        v
make test-unit
        |
        +--> vpc, eks, aws, bootstrap, eks-existing-vpc
```

As actions são fixadas por SHA, e o Dependabot propõe atualizações das actions e do provider.

Os testes de módulos são executados através de:

```bash
make test-unit
```

O mesmo comando é utilizado localmente e na pipeline, reduzindo diferenças entre a validação executada pelo desenvolvedor e a validação executada no CI.

O Trivy bloqueia a pipeline quando encontra findings `HIGH` ou `CRITICAL`. As exceções aceitas ficam em `.trivyignore`, cada uma com sua justificativa.

## Análise de segurança

O projeto utiliza Trivy para análise estática de segurança da infraestrutura e dos manifests Kubernetes:

```bash
trivy config .
```

Há duas exceções `HIGH` registradas em `.trivyignore`, cada uma com sua justificativa:

- `AWS-0039`: secrets do EKS sem chave KMS própria.
- `AWS-0132`: bucket de state do `bootstrap/` com SSE-S3 em vez de chave KMS própria.

Continuam abertos findings de severidade menor, que não bloqueiam o CI:

- `AWS-0178`: VPC Flow Logs.
- `AWS-0089`: log de acesso do bucket de state.
- `KSV-0020`, `KSV-0021` e `KSV-0125`: UID/GID e registro da imagem do workload de demonstração.
