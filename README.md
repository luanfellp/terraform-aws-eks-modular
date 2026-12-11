# Infraestrutura Modular AWS EKS com Terraform e MiniStack

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.11-623CE4?logo=terraform&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-EKS-326CE5?logo=kubernetes&logoColor=white)
![MiniStack](https://img.shields.io/badge/MiniStack-Local%20AWS%20Simulation-FF6C37)
![GitHub Actions](https://img.shields.io/badge/GitHub%20Actions-CI-2088FF?logo=github-actions&logoColor=white)

Infraestrutura como Código (IaC) modular para provisionamento de uma VPC e um cluster Amazon EKS com Terraform.

O projeto também possui um ambiente de desenvolvimento local baseado em MiniStack, permitindo validar a infraestrutura e acessar um cluster Kubernetes compatível com o fluxo EKS sem provisionar recursos reais na AWS.

Além da validação local com MiniStack, os módulos VPC e EKS possuem testes nativos do Terraform utilizando providers mockados, permitindo validar a lógica da infraestrutura sem credenciais AWS e sem criação de recursos reais.

> Este repositório é um laboratório de infraestrutura e automação. Os módulos podem servir como base para ambientes AWS reais, mas produção exige decisões adicionais de rede, segurança, observabilidade, state remoto e operação.

---

## Arquitetura

```mermaid
flowchart TB
    Internet((Internet))

    subgraph VPC["VPC 10.0.0.0/16"]
        IGW["Internet Gateway"]
        NAT["NAT Gateway"]

        subgraph Public["Public Subnets"]
            PUB1["10.0.1.0/24<br/>us-east-1a"]
            PUB2["10.0.2.0/24<br/>us-east-1b"]
        end

        subgraph Private["Private Subnets"]
            PRIV1["10.0.10.0/24<br/>us-east-1a"]
            PRIV2["10.0.20.0/24<br/>us-east-1b"]
            NODES["EKS Managed Node Group"]
        end

        EKS["Amazon EKS Cluster"]
    end

    Internet --> IGW
    IGW --> PUB1
    IGW --> PUB2

    PRIV1 --> NODES
    PRIV2 --> NODES
    NODES -->|saída| NAT
    NAT --> IGW
    EKS --> NODES
```

O ambiente atual possui:

- VPC `10.0.0.0/16`
- duas Availability Zones
- duas subnets públicas
- duas subnets privadas
- Internet Gateway e rota pública
- NAT Gateway e rota de saída das subnets privadas
- cluster EKS
- Managed Node Group
- roles e policies IAM necessárias ao cluster e aos workers

As subnets privadas saem para a internet por um único NAT Gateway, que gera custo por hora e por tráfego na AWS real.

- `single_nat_gateway = false` cria um NAT Gateway por Availability Zone (mais resiliente, mais caro).
- `enable_nat_gateway = false` remove o NAT. Nesse caso, os nodes só entram no cluster se você fornecer outra saída, como VPC Endpoints, que o módulo não cria.

---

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

---

## Estrutura do projeto

```text
.
├── .github/
│   ├── workflows/
│   │   └── terraform-ci.yml
│   └── dependabot.yml
├── bootstrap/               # bucket do state da AWS, não aplicado por este repositório
│   ├── tests/
│   │   └── bootstrap.tftest.hcl
│   ├── .terraform.lock.hcl
│   ├── main.tf
│   ├── outputs.tf
│   ├── providers.tf
│   ├── terraform.tfvars.example
│   ├── variables.tf
│   └── versions.tf
├── environments/
│   ├── aws/                 # AWS real: backend S3, não aplicado por este repositório
│   │   ├── tests/
│   │   │   └── aws.tftest.hcl
│   │   ├── .terraform.lock.hcl
│   │   ├── backend.tf
│   │   ├── lab.tf
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   ├── providers.tf
│   │   ├── variables.tf
│   │   └── versions.tf
│   └── local/
│       ├── .terraform.lock.hcl
│       ├── lab.tf
│       ├── main.tf
│       ├── outputs.tf
│       └── providers.tf
├── k8s/
│   └── app-demo.yaml
├── modules/
│   ├── eks/
│   │   ├── tests/
│   │   │   └── eks.tftest.hcl
│   │   ├── .terraform.lock.hcl
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   ├── variables.tf
│   │   └── versions.tf
│   └── vpc/
│       ├── tests/
│       │   └── vpc.tftest.hcl
│       ├── .terraform.lock.hcl
│       ├── main.tf
│       ├── outputs.tf
│       ├── variables.tf
│       └── versions.tf
├── scripts/
│   ├── doctor.sh
│   └── k3s-container.sh
├── .gitignore
├── .tflint.hcl
├── local.mk.example
├── Makefile
└── README.md
```

---

## Tecnologias

- Terraform
- AWS Provider
- Amazon EKS
- Amazon VPC
- IAM
- Kubernetes
- K3s
- MiniStack
- Docker
- kubectl
- GNU Make
- TFLint
- Trivy
- ShellCheck
- GitHub Actions

---

## Pré-requisitos

Para executar o laboratório local e toda a suíte de testes:

- Terraform >= 1.11
- Docker (com acesso ao daemon, ver abaixo)
- kubectl 1.30 a 1.32 (o K3s do lab é 1.31)
- curl
- GNU Make
- TFLint
- Trivy
- ShellCheck

Verifique:

```bash
terraform version
docker version
kubectl version --client
make --version
tflint --version
trivy --version
shellcheck --version
```

Terraform 1.11 ou superior é exigido pelo backend S3 com lock nativo (`use_lockfile`) de `environments/aws`, e também roda os testes nativos com providers mockados. O CI fixa a versão 1.11.4.

### Acesso ao Docker

Se `docker info` responder `permission denied` no `docker.sock`, há duas opções:

- adicionar o usuário ao grupo `docker`. Atenção: quem está nesse grupo tem, na prática, acesso root à máquina;
- manter o usuário fora do grupo e usar `DOCKER="sudo docker"` nos comandos do projeto, por exemplo `make kubeconfig DOCKER="sudo docker"`.

Para um servidor compartilhado, a segunda opção é a mais segura.

Use `sudo` só para o Docker, nunca `sudo make apply` (nem `sudo make init`, `plan` ou `destroy`). Rodado como root, o Terraform deixa o `terraform.tfstate` e o `.terraform` com dono root, e as execuções seguintes sem sudo falham. Por isso o `Makefile` recusa `init`, `plan`, `apply` e `destroy` sob `sudo`, com a mensagem `não rode o Terraform com sudo; só o Docker precisa (DOCKER="sudo docker")`. Se precisar mesmo assim, há o escape `ALLOW_ROOT_TERRAFORM=1`.

### Instalando o kubectl com checksum

Linux ou WSL, em uma pasta fora do repositório:

```bash
cd "$(mktemp -d)"
curl -LO https://dl.k8s.io/release/v1.31.4/bin/linux/amd64/kubectl
curl -LO https://dl.k8s.io/release/v1.31.4/bin/linux/amd64/kubectl.sha256
echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
```

Windows, PowerShell, em uma pasta fora do repositório. A última linha deve mostrar `True`:

```powershell
Invoke-WebRequest https://dl.k8s.io/release/v1.31.4/bin/windows/amd64/kubectl.exe -OutFile kubectl.exe
Invoke-WebRequest https://dl.k8s.io/release/v1.31.4/bin/windows/amd64/kubectl.exe.sha256 -OutFile kubectl.exe.sha256
(Get-FileHash kubectl.exe -Algorithm SHA256).Hash.ToLower() -eq (Get-Content kubectl.exe.sha256)
```

### Início rápido

```bash
make doctor      # checa ferramentas, Docker, MiniStack e kubeconfig
make up          # sobe o MiniStack
make init
make apply       # cria VPC, NAT, EKS e o cluster K3s dentro do MiniStack
make kubeconfig  # gera ~/.kube/ministack-local-k8s.yaml
make deploy-app
make status
```

Rode `make doctor` a qualquer momento: ele só lê o ambiente e diz o próximo passo para cada item pendente.

---

## Ambiente local

O provider AWS do ambiente `environments/local` utiliza credenciais mock e endpoints locais:

```text
EC2 -> http://localhost:4566
EKS -> http://localhost:4566
IAM -> http://localhost:4566
STS -> http://localhost:4566
```

Nenhuma credencial AWS real é necessária para esse laboratório.

### Configuração do laboratório

O nome do cluster e a região ficam em um único lugar, `environments/local/lab.tf`:

```hcl
locals {
  cluster_name = "local-k8s"
  aws_region   = "us-east-1"
}
```

O Terraform (`main.tf` e `providers.tf`) e o `Makefile` leem esses valores desse arquivo. As Availability Zones são derivadas da região (`<região>a` e `<região>b`).

- Para trocar o nome ou a região, edite só o `lab.tf`. Não defina `CLUSTER_NAME` nem `AWS_REGION` no `local.mk` ou em variáveis de ambiente: esses valores são ignorados.
- Rode `make destroy` antes de trocar o nome ou a região. Caso contrário, o Terraform tenta substituir o cluster existente e o container K3s antigo fica órfão.
- Depois da troca, rode `make doctor`: ele valida o formato do nome e da região e avisa se algo diverge.

Passar `CLUSTER_NAME=outro` na linha de comando do `make` ainda funciona para os alvos de Kubernetes (por exemplo, para gerar o kubeconfig de outro cluster), mas não muda o que o Terraform cria; o `make doctor` emite um `[aviso]` nesse caso.

---

## Subindo o MiniStack

```bash
make up
```

O MiniStack fica disponível apenas na própria máquina, em:

```text
http://localhost:4566
```

A versão da imagem é fixada em `MINISTACK_IMAGE`, no `Makefile`. Se já existir um container `ministack` criado antes, execute `make down` para recriá-lo.

> O container monta o `/var/run/docker.sock`, necessário para criar o cluster K3s. Isso equivale a acesso root à máquina: use apenas em ambiente de laboratório.

Para verificar:

```bash
docker ps
```

---

## Inicializando o Terraform

```bash
make init
```

Ou diretamente:

```bash
terraform -chdir=environments/local init
```

O lockfile do provider é versionado em:

```text
environments/local/.terraform.lock.hcl
```

Isso mantém a resolução de dependências do provider reproduzível entre execuções.

Os módulos VPC e EKS também possuem lockfiles próprios para tornar reproduzível a execução dos testes nativos:

```text
modules/vpc/.terraform.lock.hcl
modules/eks/.terraform.lock.hcl
```

Política de versão: os módulos e o ambiente local usam a mesma restrição para o provider AWS, `~> 6.0` (qualquer 6.x, nunca a 7.0 sem revisão). A versão exata fica nos três lockfiles e só muda de propósito, com `terraform init -upgrade` em um Pull Request próprio.

---

## Planejando a infraestrutura

```bash
make plan
```

---

## Aplicando a infraestrutura

```bash
make apply
```

O ambiente local provisiona os recursos simulados de VPC, IAM e EKS no MiniStack.

Os principais outputs podem ser consultados com:

```bash
terraform -chdir=environments/local output
```

Exemplo:

```text
eks_cluster_endpoint = "https://localhost:16443"
eks_cluster_name     = "local-k8s"
vpc_id               = "vpc-..."
```

---

## Acessando o Kubernetes local

O MiniStack disponibiliza o cluster EKS local através de um container K3s.

Gere um kubeconfig dedicado:

```bash
make kubeconfig
```

O `make kubeconfig` descobre sozinho o container K3s criado pelo MiniStack. O nome inclui o ID da conta mockada, por exemplo `ministack-eks-000000000000-us-east-1-local-k8s`. Se houver mais de um container correspondente, defina `K3S_CONTAINER=<nome>`.

O arquivo é salvo em:

```text
~/.kube/ministack-local-k8s.yaml
```

Ele tem permissão 600. Rodando com `sudo`, o arquivo vai para o home de quem chamou o `sudo`, com o dono e o grupo dessa pessoa. Se esse home não for encontrado, o `make` avisa e usa o `HOME` atual.

O Makefile não sobrescreve o kubeconfig principal em:

```text
~/.kube/config
```

O endpoint local utilizado é:

```text
https://127.0.0.1:16443
```

O contexto configurado é:

```text
ministack-local-k8s
```

Para validar o acesso:

```bash
make status
```

Ou:

```bash
kubectl \
  --kubeconfig ~/.kube/ministack-local-k8s.yaml \
  get nodes
```

---

## Aplicação Kubernetes de demonstração

O manifesto:

```text
k8s/app-demo.yaml
```

provisiona:

- namespace `demo`
- Deployment `demo-app`
- 2 réplicas
- NGINX unprivileged
- readiness probe
- liveness probe
- requests e limits de CPU/memória
- Service `ClusterIP` na porta `80`

O workload também utiliza controles adicionais de segurança:

- execução como usuário não root
- `allowPrivilegeEscalation: false`
- filesystem root read-only
- remoção das Linux capabilities
- seccomp `RuntimeDefault`
- service account token não montado automaticamente

Faça o deploy:

```bash
make deploy-app
```

O target executa o `kubectl apply` e aguarda o rollout do Deployment.

Valide:

```bash
make status
```

Exemplo de estado saudável:

```text
deployment.apps/demo-app   2/2

pod/demo-app-...           1/1   Running
pod/demo-app-...           1/1   Running

service/demo-service       ClusterIP   ...   80/TCP
```

---

## Testando a aplicação

Faça um port-forward:

```bash
kubectl \
  --kubeconfig ~/.kube/ministack-local-k8s.yaml \
  port-forward \
  -n demo \
  svc/demo-service \
  8080:80
```

Em outro terminal:

```bash
curl -I http://localhost:8080
```

Resposta esperada:

```text
HTTP/1.1 200 OK
```

---

## Comandos disponíveis

```bash
make up
make down

make init
make plan
make apply
make destroy

make doctor
make kubeconfig
make tunnel
make deploy-app
make status

make fmt
make fmt-check
make lint
make validate
make validate-all
make test-unit
make test
```

### Terraform

`make init`

Inicializa providers e dependências Terraform.

`make plan`

Gera o execution plan.

`make apply`

Aplica a infraestrutura local.

`make destroy`

Remove os recursos gerenciados pelo Terraform.

### Kubernetes

`make kubeconfig`

Obtém o kubeconfig do cluster K3s criado pelo MiniStack e gera um arquivo dedicado.

`make deploy-app`

Aplica o workload de demonstração e aguarda o rollout.

`make status`

Exibe node, Deployment, Pods e Service do ambiente de demonstração.

`make doctor`

Diagnóstico somente leitura do ambiente: ferramentas, configuração do laboratório (`lab.tf`), dono do state do Terraform, Docker, MiniStack, container K3s e kubeconfig. Do state ele só consulta o dono dos arquivos, nunca o conteúdo.

`kubeconfig`, `deploy-app`, `status`, `doctor` e `tunnel` só valem para `environments/local`; com outro `ENV_DIR` eles recusam rodar.

`make tunnel`

Abre o túnel SSH para a API do K3s, a partir da máquina que vai usar o `kubectl`. Exige `TUNNEL_HOST` (ver `local.mk.example`).

### Qualidade

`make fmt`

Formata os arquivos Terraform.

`make fmt-check`

Verifica formatação sem modificar os arquivos.

`make lint`

Executa TFLint, ShellCheck e Trivy, com a mesma severidade (`HIGH`/`CRITICAL`) e o mesmo `.trivyignore` do CI.

`make validate`

Inicializa Terraform sem backend e executa:

```bash
terraform validate
```

`make validate-all`

Roda `init -backend=false` e `validate` em `environments/local`, `environments/aws` e `bootstrap`, como o CI.

`make test-unit`

Executa os testes nativos dos módulos VPC e EKS, de `environments/aws` e de `bootstrap` utilizando providers AWS mockados.

Esses testes validam a lógica dos módulos sem credenciais AWS e sem provisionar recursos reais.

`make test`

Executa o conjunto completo de validações locais:

- Terraform format check
- TFLint
- ShellCheck
- Trivy
- Terraform validate nas três raízes
- testes nativos de VPC, EKS, `environments/aws` e `bootstrap`

---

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

Resultado atual:

```text
tests/vpc.tftest.hcl... in progress
  run "creates_default_vpc_topology"... pass
  run "supports_custom_three_az_topology"... pass
  run "creates_single_nat_gateway_by_default"... pass
  run "creates_one_nat_gateway_per_az"... pass
  run "allows_disabling_nat_gateway"... pass
  run "wraps_availability_zones_when_there_are_more_subnets"... pass
  run "tags_subnets_with_the_cluster_name"... pass
tests/vpc.tftest.hcl... pass

Success! 7 passed, 0 failed.
```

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

Resultado atual:

```text
tests/eks.tftest.hcl... in progress
  run "creates_default_eks_topology"... pass
  run "supports_custom_node_group_configuration"... pass
  run "supports_restricted_public_endpoint"... pass
  run "rejects_unrestricted_public_endpoint"... pass
  run "rejects_invalid_node_group_scaling"... pass
  run "attaches_required_managed_policies"... pass
  run "rejects_cluster_name_too_long_for_iam_roles"... pass
tests/eks.tftest.hcl... pass

Success! 7 passed, 0 failed.
```

### Resultado consolidado

```text
VPC: 7 passed
EKS: 7 passed
environments/aws: 4 passed
bootstrap: 3 passed

Total: 21 passed, 0 failed
```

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
        +--> local, aws, bootstrap
        |
        v
make test-unit
        |
        +--> vpc, eks, aws, bootstrap
```

As actions são fixadas por SHA, e o Dependabot propõe atualizações das actions e do provider.

Os testes de módulos são executados através de:

```bash
make test-unit
```

O mesmo comando é utilizado localmente e na pipeline, reduzindo diferenças entre a validação executada pelo desenvolvedor e a validação executada no CI.

O Trivy bloqueia a pipeline quando encontra findings `HIGH` ou `CRITICAL`. As exceções aceitas ficam em `.trivyignore`, cada uma com sua justificativa.

---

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

---

## Validação realizada

O ambiente foi validado com:

```text
Terraform configuration valid

Terraform native tests:
  VPC: 7/7 passed
  EKS: 7/7 passed
  environments/aws: 4/4 passed
  bootstrap: 3/3 passed
  Total: 21 passed, 0 failed

Infrastructure refresh:
  0 added
  0 changed
  0 destroyed

Kubernetes node:
  Ready

Deployment:
  2/2 available

Pods:
  2/2 Running

Service:
  ClusterIP

Container runtime:
  non-root

HTTP application test:
  HTTP/1.1 200 OK
```

Também foi validada a execução repetida de:

```bash
make deploy-app
```

mantendo os recursos sem recriações desnecessárias.

---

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

---

## Uso em AWS real

Os módulos foram estruturados para separar componentes de VPC e EKS e permitir evolução para ambientes AWS reais.

O ambiente local e os testes mockados existem para reduzir a necessidade de provisionamento durante o desenvolvimento, mas não substituem completamente testes de integração com serviços AWS reais.

### Ambiente `environments/aws` (código pronto, nunca aplicado aqui)

O repositório tem o código de um ambiente AWS real, mas **nada foi aplicado em conta AWS**, e os testes com providers mockados não substituem isso. Para usar, o dono da conta faz estes passos, nesta ordem, sem `sudo`:

1. Copie e preencha o bootstrap:
   ```bash
   cp bootstrap/terraform.tfvars.example bootstrap/terraform.tfvars
   ```
   Edite `allowed_account_ids` com o ID da conta.
2. Crie o bucket de state (uma vez, com state local):
   ```bash
   terraform -chdir=bootstrap init
   terraform -chdir=bootstrap apply
   ```
   Guarde `bootstrap/terraform.tfstate` com backup. Ele guarda o bucket que guarda o state dos outros ambientes.
3. Configure o backend de `environments/aws`:
   ```bash
   cp environments/aws/backend.hcl.example environments/aws/backend.hcl
   cp environments/aws/terraform.tfvars.example environments/aws/terraform.tfvars
   ```
   Em `backend.hcl`, troque `bucket` pelo valor de `tfstate_bucket` (saída do bootstrap). Em `terraform.tfvars`, ponha o ID da conta em `allowed_account_ids`.
4. Planeje e aplique, sempre com confirmação interativa:
   ```bash
   make init ENV_DIR=environments/aws
   make plan ENV_DIR=environments/aws
   make apply ENV_DIR=environments/aws
   ```
   Em `environments/aws`, `apply` nunca usa `-auto-approve`. `destroy` exige `CONFIRM=<cluster_name>`, o nome em `environments/aws/lab.tf`:
   ```bash
   make destroy ENV_DIR=environments/aws CONFIRM=eks-modular-dev
   ```

**Ainda não validado em conta real:** o lock no S3, a permissão da conta para o provider e o custo efetivo do ambiente (EKS, NAT Gateway e nós). Os testes provam a lógica do código, não a AWS. O endpoint EKS é privado; o acesso a partir de fora fica para o próximo passo.

Antes de utilizar uma implementação equivalente em produção, considere pelo menos:

- NAT Gateway por AZ e VPC Endpoints
- VPC Flow Logs
- controle de acesso ao endpoint EKS
- EKS control plane logging
- gestão de secrets e criptografia
- EKS Access Entries
- EKS Pod Identity ou mecanismo equivalente de workload identity
- observabilidade
- add-ons gerenciados do EKS
- Network Policies
- Pod Security Standards
- políticas de backup
- disaster recovery
- estratégia de atualização do Kubernetes
- atualização controlada dos Managed Node Groups
- controles adicionais de segurança e compliance

A estratégia planejada é manter os mesmos módulos reutilizáveis para:

```text
modules/
├── vpc
└── eks
```

e consumir esses módulos em ambientes diferentes:

```text
                 modules/
              ┌──────┴──────┐
              │             │
             vpc           eks
              │             │
              └──────┬──────┘
                     │
          ┌──────────┴──────────┐
          │                     │
 environments/local     environments/aws
          │                     │
    MiniStack / K3s          AWS real
    local validation        production
```

O objetivo é evitar a criação de uma implementação específica para laboratório e outra completamente diferente para produção.

---

## Acesso a partir de outra máquina

A API do K3s escuta só em `127.0.0.1` da VM, de propósito. Não exponha a porta na rede, não use `ssh -g` e não desligue a verificação TLS. Para acessar de outra máquina, use um túnel SSH.

Na sua máquina, abra o túnel e deixe o terminal aberto:

```bash
make tunnel TUNNEL_HOST=<host-da-vm> TUNNEL_USER=<usuario>
```

Sem o `make`, o equivalente é `ssh -N -L 127.0.0.1:16443:127.0.0.1:16443 <usuario>@<host-da-vm>`.

Copie o kubeconfig. Ele é uma credencial de administrador: mantenha a permissão 600 e nunca o versione nem o envie por chat ou e-mail.

```bash
scp <usuario>@<host-da-vm>:.kube/ministack-local-k8s.yaml ~/.kube/
chmod 600 ~/.kube/ministack-local-k8s.yaml
kubectl --kubeconfig ~/.kube/ministack-local-k8s.yaml get nodes
```

Se o arquivo na VM for de root, copie primeiro para o home do usuário, com `sudo install -m 600 -o <usuario> /root/.kube/ministack-local-k8s.yaml ~/ministack-local-k8s.yaml`, e apague essa cópia depois.

No WSL, o túnel e o `kubectl` precisam rodar dentro do WSL, porque o `127.0.0.1` do Windows não é o do WSL. Guarde o kubeconfig no sistema de arquivos do WSL (`~/.kube`), não em `/mnt/c`, para a permissão 600 valer.

No Windows, com o OpenSSH nativo, use os mesmos comandos com `$HOME\.kube\`. Para restringir o arquivo ao seu usuário:

```powershell
icacls "$HOME\.kube\ministack-local-k8s.yaml" /inheritance:r /grant:r "$env:USERNAME:F"
```

## Diagnóstico e solução de problemas

`make doctor` mostra, para cada item, `[ok]`, `[falta]` (bloqueia), `[pendente]` (etapa ainda não feita) ou `[aviso]`, com o comando que resolve. Ele não altera nada.

| Erro ou sintoma | Causa provável | Correção |
|---|---|---|
| `nenhum container K3s para o cluster` | o `make apply` ainda não rodou, ou o nome do cluster mudou | `make doctor`, depois `make apply` |
| `kubectl nao encontrado` | kubectl não instalado | seção Pré-requisitos |
| `permission denied ... docker.sock` | usuário sem acesso ao Docker | ver "Acesso ao Docker" |
| `connection refused 127.0.0.1:16443` | túnel fechado (acesso remoto) ou container parado | reabra `make tunnel`; `make doctor` |
| `localhost:8080` recusado | kubectl sem kubeconfig carregado | use `--kubeconfig ~/.kube/ministack-local-k8s.yaml` ou defina `KUBECONFIG` |
| `yaml: did not find expected key` | kubeconfig corrompido, por exemplo com prompt de senha gravado no arquivo | copie o arquivo de novo |
| container `ministack` usa outra imagem | container criado antes da versão fixada | `make down` e depois `make up` |
| `kubeconfig pertence a root` | arquivo criado por `sudo` em versão anterior | `sudo rm` do arquivo e `make kubeconfig` sem sudo |
| `state do Terraform não pertence a <usuario>` ou `permission denied` no `terraform.tfstate` | `make apply` (ou outro alvo do Terraform) rodado com `sudo` | `sudo chown <usuario>: environments/local/terraform.tfstate*` (e `sudo chown -R <usuario>: environments/local/.terraform`, se o `make doctor` apontar); depois rode o Terraform sem sudo |
| `não rode o Terraform com sudo` | `sudo make init/plan/apply/destroy` | rode sem `sudo`; para o Docker, use `DOCKER="sudo docker"` |

## Destruindo o ambiente

Para remover os recursos controlados pelo Terraform:

```bash
make destroy
```

Se o `make doctor` listar containers `ministack-eks-*` órfãos, remova-os manualmente com `docker rm -f <nome>` depois de confirmar que não são mais usados.

Para remover o container do MiniStack:

```bash
make down
```

---

## Objetivo do projeto

Este projeto demonstra práticas de:

- Infrastructure as Code
- modularização Terraform
- automação com GNU Make
- validação local de infraestrutura AWS
- Kubernetes
- Amazon EKS
- CI para IaC
- lint de Terraform
- análise de segurança de infraestrutura
- versionamento reproduzível de providers
- testes nativos do Terraform
- mocking do AWS Provider
- validação automatizada de módulos Terraform
- testes de infraestrutura sem provisionamento AWS
- Kubernetes workload validation
- workflow baseado em feature branches e Pull Requests

O objetivo de longo prazo é evoluir o projeto para uma base de infraestrutura próxima de um cenário production-ready, mantendo a possibilidade de executar a maior parte das validações localmente e sem custos de provisionamento na AWS.
