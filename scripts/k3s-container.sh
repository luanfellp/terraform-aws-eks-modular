#!/usr/bin/env bash
# Imprime o nome do container K3s que o MiniStack cria para um cluster EKS.
# O MiniStack inclui o ID da conta mockada no nome, ex.:
#   ministack-eks-000000000000-us-east-1-local-k8s
# Uso: k3s-container.sh CLUSTER_NAME REGION   (DOCKER pode ser "sudo docker")
set -o pipefail

cluster="${1:?uso: k3s-container.sh CLUSTER_NAME REGION}"
region="${2:?uso: k3s-container.sh CLUSTER_NAME REGION}"
read -r -a docker_cmd <<< "${DOCKER:-docker}"

pattern="^ministack-eks-[0-9]{12}-${region}-${cluster}\$"
names="$("${docker_cmd[@]}" ps -a --format '{{.Names}}')" || exit 1
matches="$(grep -E "$pattern" <<< "$names" || true)"
count="$(grep -c . <<< "$matches" || true)"

if [ "$count" -eq 0 ]; then
  echo "Erro: nenhum container K3s para o cluster '$cluster' em $region. Rode 'make apply' primeiro." >&2
  exit 1
fi

if [ "$count" -gt 1 ]; then
  echo "Erro: mais de um container corresponde. Defina K3S_CONTAINER=<nome> no make:" >&2
  while read -r name; do printf '  %s\n' "$name"; done <<< "$matches" >&2
  exit 2
fi

printf '%s\n' "$matches"
