#!/usr/bin/env bash
# Diagnóstico somente leitura do ambiente local. Não cria, remove nem altera nada.
# Cada linha é [ok], [falta] (bloqueia), [pendente] (etapa ainda não feita) ou [aviso].
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
read -r -a docker_cmd <<< "${DOCKER:-docker}"
problemas=0

ok()       { printf '[ok]       %s\n' "$1"; }
aviso()    { printf '[aviso]    %s\n' "$1"; }
pendente() { printf '[pendente] %s\n           -> %s\n' "$1" "$2"; }
falta()    { printf '[falta]    %s\n           -> %s\n' "$1" "$2"; problemas=$((problemas + 1)); }

# 1. Ferramentas
for tool in docker kubectl terraform curl; do
  if command -v "$tool" >/dev/null 2>&1; then
    ok "$tool encontrado"
  else
    falta "$tool não encontrado" "instale conforme README > Pré-requisitos"
  fi
done

# 2. Acesso ao daemon Docker
if "${docker_cmd[@]}" info >/dev/null 2>&1; then
  ok "daemon Docker acessível (${DOCKER:-docker})"
else
  falta "sem acesso ao daemon Docker" "adicione o usuário ao grupo docker (equivale a root) ou rode os comandos com DOCKER=\"sudo docker\""
  echo "Resumo: não dá para checar o restante sem o Docker."
  exit 1
fi

if [ "$(id -u)" = "0" ]; then
  aviso "executando como root: o kubeconfig vai para $KUBECONFIG_FILE"
fi

# 3. Container e API do MiniStack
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

# 4. Container K3s criado pelo MiniStack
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

# 5. Kubeconfig
if [ -f "$KUBECONFIG_FILE" ]; then
  owner="$(stat -c %U "$KUBECONFIG_FILE")"
  mode="$(stat -c %a "$KUBECONFIG_FILE")"
  if [ "$owner" = "$(id -un)" ]; then
    ok "kubeconfig pertence a $owner"
  else
    falta "kubeconfig pertence a $owner, não a $(id -un)" "rode 'make kubeconfig' sem sudo (ou com DOCKER=\"sudo docker\")"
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

# 6. Coerência entre Makefile e Terraform
tf_name="$(grep -E 'cluster_name[[:space:]]*=[[:space:]]*"' "$ENV_DIR/main.tf" 2>/dev/null | head -n1 | sed -E 's/.*"([^"]+)".*/\1/')"
if [ -z "$tf_name" ]; then
  aviso "não consegui ler cluster_name em $ENV_DIR/main.tf"
elif [ "$tf_name" = "$CLUSTER_NAME" ]; then
  ok "CLUSTER_NAME ($CLUSTER_NAME) bate com $ENV_DIR/main.tf"
else
  falta "CLUSTER_NAME=$CLUSTER_NAME no Makefile, mas $ENV_DIR/main.tf usa $tf_name" "ajuste CLUSTER_NAME (ou local.mk) para $tf_name"
fi

echo
if [ "$problemas" -eq 0 ]; then
  echo "Resumo: nenhum bloqueio encontrado."
else
  echo "Resumo: $problemas item(ns) [falta] para resolver."
fi
exit "$problemas"
