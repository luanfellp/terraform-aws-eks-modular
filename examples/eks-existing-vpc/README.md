# Criar EKS em uma VPC existente

Execute os comandos na raiz do repositório com Terraform 1.11 ou superior, GNU Make, credenciais AWS e um bucket S3 para o state. Se precisar criar o bucket, siga os passos de bootstrap do [guia AWS](../../docs/aws.md).

1. Escolha pelo menos duas subnets privadas da mesma VPC, em AZs distintas e na região do cluster. A rede precisa ter DNS funcional e saída para os serviços usados pelos nós, por NAT ou VPC endpoints apropriados. As rotas e subnets seguem sob gestão de quem opera a VPC.
2. Copie os dois modelos.

   ```bash
   dir=examples/eks-existing-vpc
   cp "$dir/backend.hcl.example" "$dir/backend.hcl"
   cp "$dir/terraform.tfvars.example" "$dir/terraform.tfvars"
   ```

3. Em `backend.hcl`, preencha o bucket, a região do bucket e uma chave exclusiva para esta implantação. Em `terraform.tfvars`, informe a conta, a região do cluster, o nome e os IDs reais das subnets.
4. Inicialize e confira o plano.

   ```bash
   make init ENV_DIR="$dir"
   make plan ENV_DIR="$dir"
   ```

   O plano inclui EKS, Managed Node Group, roles e associações IAM. Quando decidir provisionar, execute `make apply ENV_DIR="$dir"` e revise a confirmação. O cluster e os nós geram custos. O acesso ao endpoint privado exige conectividade à rede e identidade autorizada.
5. Para remover a implantação, consulte o nome registrado no state e informe esse valor em `CONFIRM`.

   ```bash
   terraform -chdir="$dir" output -raw eks_cluster_name
   make destroy ENV_DIR="$dir" CONFIRM=eks-existing-dev
   ```
