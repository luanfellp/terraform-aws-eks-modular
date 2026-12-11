# Laboratório local com MiniStack e K3s

Execute os comandos na raiz do repositório.

## Início rápido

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

Consulte os [pré-requisitos](#pré-requisitos) para preparar a máquina.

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

Política de versão: os módulos e o ambiente local usam a mesma restrição para o provider AWS, `~> 6.0` (qualquer 6.x, nunca a 7.0 sem revisão). A versão exata fica nos lockfiles versionados e só muda de propósito, com `terraform init -upgrade` em um Pull Request próprio.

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

Roda `init -backend=false` e `validate` em `environments/local`, `environments/aws`, `bootstrap` e `examples/eks-existing-vpc`, como o CI.

`make test-unit`

Executa os testes nativos dos módulos VPC e EKS, de `environments/aws` , de `bootstrap` e de `examples/eks-existing-vpc` utilizando providers AWS mockados.

Esses testes validam a lógica dos módulos sem credenciais AWS e sem provisionar recursos reais.

`make test`

Executa o conjunto completo de validações locais:

- Terraform format check
- TFLint
- ShellCheck
- Trivy
- Terraform validate nas raízes de implantação e no bootstrap
- testes nativos de VPC, EKS, `environments/aws`, `bootstrap` e `examples/eks-existing-vpc`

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
