#!/usr/bin/env bash
# Diagnóstico somente leitura do ambiente local. Não cria, remove nem altera nada.
# Cada linha é [ok], [falta] (bloqueia), [pendente] (etapa ainda não feita) ou [aviso].
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
read -r -a docker_cmd <<< "${DOCKER:-docker}"
problemas=0

# Dono esperado dos arquivos do laboratório: quem chamou o sudo, ou o usuário atual.
if [ "$(id -u)" = "0" ] && [ -n "${SUDO_USER:-}" ]; then
  usuario="$SUDO_USER"
  via_sudo=1
else
  usuario="$(id -un)"
  via_sudo=0
fi

ok()       { printf '[ok]       %s\n' "$1"; }
aviso()    { printf '[aviso]    %s\n' "$1"; }
pendente() { printf '[pendente] %s\n           -> %s\n' "$1" "$2"; }
falta()    { printf '[falta]    %s\n           -> %s\n' "$1" "$2"; problemas=$((problemas + 1)); }

# 1. Ferramentas
for tool in docker kubectl terraform curl; do
  if command -v "$tool" >/dev/null 2>&1; then
    ok "$tool encontrado"
  else
    falta "$tool não encontrado" "instale conforme docs/laboratorio-local.md"
  fi
done

# Versões mínimas: Terraform pelo backend S3 com lock nativo; kubectl até uma
# versão minor de distância do K3s.
TF_MIN=1.11
K3S_MINOR=31

version_at_least() {
  [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" = "$2" ]
}

if command -v terraform >/dev/null 2>&1; then
  tf_version="$(terraform version 2>/dev/null | sed -nE '1s/^Terraform v([0-9]+\.[0-9]+).*/\1/p')"
  if [ -z "$tf_version" ]; then
    aviso "não consegui ler a versão do terraform"
  elif version_at_least "$tf_version" "$TF_MIN"; then
    ok "terraform $tf_version (mínimo $TF_MIN)"
  else
    falta "terraform $tf_version encontrado; o projeto exige $TF_MIN ou mais novo" "atualize o Terraform (docs/laboratorio-local.md)"
  fi
fi

if command -v kubectl >/dev/null 2>&1; then
  kube_version="$(kubectl version --client 2>/dev/null | sed -nE 's/^Client Version: v([0-9]+\.[0-9]+).*/\1/p')"
  kube_min="1.$((K3S_MINOR - 1))"
  kube_max="1.$((K3S_MINOR + 1))"
  if [ -z "$kube_version" ]; then
    aviso "não consegui ler a versão do kubectl"
  elif version_at_least "$kube_version" "$kube_min" && version_at_least "$kube_max" "$kube_version"; then
    ok "kubectl $kube_version (compatível com o K3s 1.$K3S_MINOR)"
  else
    aviso "kubectl $kube_version fora da faixa suportada com o K3s 1.$K3S_MINOR ($kube_min a $kube_max)"
  fi
fi

# 2. Configuração do laboratório (só lê o lab.tf; não depende de state nem de Docker)
ENV_DIR="${ENV_DIR:-environments/local}"
LAB_FILE="${LAB_FILE:-$ENV_DIR/lab.tf}"
lab_value() {
  sed -nE "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\"([^\"]*)\".*/\\1/p" "$LAB_FILE" 2>/dev/null | head -n1
}
if [ -r "$LAB_FILE" ]; then
  lab_name="$(lab_value cluster_name)"
  lab_region="$(lab_value aws_region)"
  if [[ "$lab_name" =~ ^[0-9A-Za-z][0-9A-Za-z_-]{0,44}$ ]]; then
    ok "cluster_name em $LAB_FILE: $lab_name"
  else
    falta "cluster_name ausente ou inválido em $LAB_FILE: '$lab_name'" "use letras, números, - ou _ (até 45 caracteres, começando por letra ou número)"
  fi
  if [[ "$lab_region" =~ ^[a-z]{2}(-[a-z]+)+-[0-9]+$ ]]; then
    ok "aws_region em $LAB_FILE: $lab_region"
  else
    falta "aws_region ausente ou inválida em $LAB_FILE: '$lab_region'" "use o formato de uma região AWS: duas letras, uma ou mais partes em minúsculas e um número, separados por hífen"
  fi
else
  lab_name=""
  lab_region=""
  falta "não encontrei $LAB_FILE" "restaure o arquivo com 'git checkout -- $LAB_FILE'"
fi

# Valores efetivos do make. Sem make (bash scripts/doctor.sh), vale o lab.tf.
CLUSTER_NAME="${CLUSTER_NAME:-$lab_name}"
AWS_REGION="${AWS_REGION:-$lab_region}"
for var in CLUSTER_NAME AWS_REGION; do
  origin_var="${var}_ORIGIN"
  effective="${!var}"
  if [ "$var" = CLUSTER_NAME ]; then expected="$lab_name"; else expected="$lab_region"; fi
  if [ "${!origin_var:-}" = "command line" ]; then
    if [ "$effective" != "$expected" ]; then
      aviso "$var=$effective veio da linha de comando; o Terraform continua usando '$expected' de $LAB_FILE"
    else
      aviso "$var definido na linha de comando (mesmo valor de $LAB_FILE); não é necessário"
    fi
  elif [ -n "$expected" ] && [ "$effective" != "$expected" ]; then
    falta "$var=$effective no make, mas $LAB_FILE usa $expected" "edite só $LAB_FILE e não defina $var em outro lugar"
  fi
done
if [ -f "$SCRIPT_DIR/../local.mk" ] && grep -Eq '^[[:space:]]*(export[[:space:]]+)?(CLUSTER_NAME|AWS_REGION)[[:space:]]*[:?+!]*=' "$SCRIPT_DIR/../local.mk"; then
  aviso "local.mk define CLUSTER_NAME ou AWS_REGION; esses valores são ignorados (a fonte é $LAB_FILE)"
fi

# 3. State do Terraform: só o dono dos arquivos (stat); o conteúdo nunca é lido.
state_alheio=""
state_existe=0
for f in "$ENV_DIR"/terraform.tfstate "$ENV_DIR"/terraform.tfstate.*; do
  [ -e "$f" ] || continue
  state_existe=1
  dono="$(stat -c %U "$f")"
  [ "$dono" = "$usuario" ] || state_alheio="$state_alheio ${f##*/} ($dono)"
done
if [ "$state_existe" = 0 ]; then
  pendente "sem terraform.tfstate em $ENV_DIR (normal antes do primeiro apply)" "make init && make apply"
elif [ -n "$state_alheio" ]; then
  falta "state do Terraform não pertence a $usuario:$state_alheio" "sudo chown $usuario: $ENV_DIR/terraform.tfstate*  (depois rode o Terraform sem sudo)"
else
  ok "terraform.tfstate pertence a $usuario"
fi
if [ -d "$ENV_DIR/.terraform" ]; then
  alheio="$(find "$ENV_DIR/.terraform" ! -user "$usuario" -print -quit 2>/dev/null)"
  if [ -n "$alheio" ]; then
    falta "$ENV_DIR/.terraform tem arquivos de outro usuário (ex.: $alheio, de $(stat -c %U "$alheio"))" "sudo chown -R $usuario: $ENV_DIR/.terraform"
  else
    ok "$ENV_DIR/.terraform pertence a $usuario"
  fi
else
  pendente "$ENV_DIR/.terraform não existe" "make init"
fi

# 4. Acesso ao daemon Docker
if "${docker_cmd[@]}" info >/dev/null 2>&1; then
  ok "daemon Docker acessível (${DOCKER:-docker})"
else
  falta "sem acesso ao daemon Docker" "adicione o usuário ao grupo docker (equivale a root) ou rode os comandos com DOCKER=\"sudo docker\""
  echo "Resumo: não dá para checar o restante sem o Docker."
  exit 1
fi

if [ "$via_sudo" = 1 ]; then
  aviso "executando com sudo: o kubeconfig vai para $KUBECONFIG_FILE, com dono $usuario. Use sudo só para o Docker (DOCKER=\"sudo docker\"), nunca para o Terraform"
elif [ "$(id -u)" = "0" ]; then
  aviso "executando como root: o kubeconfig vai para $KUBECONFIG_FILE"
fi

# 5. Container e API do MiniStack
if "${docker_cmd[@]}" inspect "$MINISTACK_NAME" >/dev/null 2>&1; then
  img="$("${docker_cmd[@]}" inspect -f '{{.Config.Image}}' "$MINISTACK_NAME")"
  running="$("${docker_cmd[@]}" inspect -f '{{.State.Running}}' "$MINISTACK_NAME")"
  bind="$("${docker_cmd[@]}" port "$MINISTACK_NAME" 4566/tcp 2>/dev/null | head -n1)"

  if [ "$img" = "$MINISTACK_IMAGE" ]; then
    ok "container $MINISTACK_NAME usa $img"
  else
    falta "container $MINISTACK_NAME usa $img (esperado $MINISTACK_IMAGE)" "make down && make up"
  fi

  if [ "$running" = "true" ]; then
    ok "container $MINISTACK_NAME em execução"
  else
    falta "container $MINISTACK_NAME parado" "make up"
  fi

  case "$bind" in
    *"127.0.0.1:"*) ok "porta do MiniStack limitada a localhost" ;;
    "") ;;
    *) aviso "porta do MiniStack exposta além do localhost: $bind" ;;
  esac
else
  pendente "container $MINISTACK_NAME não existe" "make up"
fi

if curl -s -o /dev/null -m 5 "http://127.0.0.1:$MINISTACK_PORT"; then
  ok "MiniStack respondendo em 127.0.0.1:$MINISTACK_PORT"
else
  aviso "MiniStack não respondeu em 127.0.0.1:$MINISTACK_PORT (normal se 'make up' ainda não rodou)"
fi

# 6. Container K3s criado pelo MiniStack
k3s="$(bash "$SCRIPT_DIR/k3s-container.sh" "$CLUSTER_NAME" "$AWS_REGION" 2>/dev/null)"
if [ -n "$k3s" ]; then
  ok "container K3s do cluster $CLUSTER_NAME: $k3s"
  k3s_port="$("${docker_cmd[@]}" port "$k3s" 6443/tcp 2>/dev/null | head -n1 | sed 's/.*://')"
  if [ -n "$k3s_port" ]; then
    ok "API do K3s publicada em $k3s_port"
  else
    aviso "porta 6443 do K3s não publicada; o make kubeconfig usará K3S_API_PORT=$K3S_API_PORT"
  fi
else
  pendente "container K3s do cluster $CLUSTER_NAME não encontrado" "make apply (depois do make up e make init)"
fi

"${docker_cmd[@]}" ps -a --format '{{.Names}}' 2>/dev/null \
  | grep '^ministack-eks-' | grep -vx "$k3s" \
  | while read -r orphan; do
      aviso "container K3s órfão ou de outro cluster: $orphan (remova manualmente se não for usar)"
    done

# 7. Kubeconfig
if [ -f "$KUBECONFIG_FILE" ]; then
  owner="$(stat -c %U "$KUBECONFIG_FILE")"
  mode="$(stat -c %a "$KUBECONFIG_FILE")"
  if [ "$owner" = "$usuario" ]; then
    ok "kubeconfig pertence a $owner"
  else
    falta "kubeconfig pertence a $owner, não a $usuario" "sudo chown $usuario: $KUBECONFIG_FILE  (ou apague e rode 'make kubeconfig' sem sudo, com DOCKER=\"sudo docker\" se preciso)"
  fi
  if [ "$mode" = "600" ]; then
    ok "permissão do kubeconfig: 600"
  else
    aviso "permissão do kubeconfig é $mode; o recomendado é 600"
  fi
  if command -v kubectl >/dev/null 2>&1 && kubectl --kubeconfig "$KUBECONFIG_FILE" --request-timeout=5s get --raw /readyz >/dev/null 2>&1; then
    ok "API do cluster respondendo com o kubeconfig"
  else
    aviso "API do cluster não respondeu (em acesso remoto, confira o 'make tunnel')"
  fi
else
  pendente "kubeconfig não existe em $KUBECONFIG_FILE" "make kubeconfig"
fi

echo
if [ "$problemas" -eq 0 ]; then
  echo "Resumo: nenhum bloqueio encontrado."
else
  echo "Resumo: $problemas item(ns) [falta] para resolver."
fi
exit "$problemas"
