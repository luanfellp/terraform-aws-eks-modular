# Criar VPC e EKS na AWS

Execute os comandos na raiz do repositório com Terraform 1.11 ou superior, GNU Make e credenciais para a conta escolhida. O perfil padrão cria duas AZs, um NAT Gateway e dois workers t3.medium. A aplicação do plano gera custos na AWS.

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
   Em `backend.hcl`, informe o bucket do bootstrap e a região desse bucket. Para criar clusters independentes no mesmo bucket, atribua uma `key` diferente a cada state antes de inicializar o backend. Um novo perfil aplicado ao mesmo state pode substituir recursos existentes.

   Edite apenas `terraform.tfvars` para adaptar o cluster. O exemplo traz conta, nome, região, versão do Kubernetes, CIDR da VPC, AZs, subnets, NAT e escala do node group. Para usar três AZs com saída independente, informe as três AZs, um CIDR público e um privado para cada uma e `nat_mode = "per_az"`. Os CIDRs devem pertencer à VPC e as AZs à região escolhida. O perfil padrão usa duas AZs, um NAT e dois workers `t3.medium`.
4. Planeje e aplique, sempre com confirmação interativa:
   ```bash
   make init ENV_DIR=environments/aws
   make plan ENV_DIR=environments/aws
   make apply ENV_DIR=environments/aws
   ```
   Em `environments/aws`, `apply` nunca usa `-auto-approve`. `destroy` exige `CONFIRM=<cluster_name>`, o nome do cluster registrado no state. Consulte-o com `terraform -chdir=environments/aws output -raw eks_cluster_name`:
   ```bash
   make destroy ENV_DIR=environments/aws CONFIRM=eks-modular-dev
   ```

O endpoint do EKS é privado. Para usar kubectl, execute-o em uma máquina com conectividade até o endpoint e com identidade autorizada no cluster.
