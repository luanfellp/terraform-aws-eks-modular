-include local.mk

ENV_DIR ?= environments/local

DOCKER ?= docker
MINISTACK_NAME ?= ministack
MINISTACK_IMAGE ?= ministackorg/ministack:1.5.47-full
MINISTACK_PORT ?= 4566
AWS_REGION ?= us-east-1
CLUSTER_NAME ?= local-k8s

# Vazio = descobrir o container K3s criado pelo MiniStack (scripts/k3s-container.sh).
K3S_CONTAINER ?=
K3S_API_PORT ?= 16443
KUBE_CONTEXT ?= ministack-local-k8s

# Com sudo, o kubeconfig vai para o HOME de quem chamou o sudo, com o dono correto.
ifeq ($(shell id -u),0)
  ifdef SUDO_USER
    KUBE_HOME ?= $(shell getent passwd "$(SUDO_USER)" | cut -d: -f6)
    KUBE_OWNER_OPT = -o $(SUDO_USER) -g $(SUDO_USER)
  endif
endif
KUBE_HOME ?= $(HOME)
KUBE_OWNER_OPT ?=
KUBECONFIG_FILE ?= $(KUBE_HOME)/.kube/ministack-$(CLUSTER_NAME).yaml

# Acesso remoto: definir em local.mk (ver local.mk.example), nunca aqui.
TUNNEL_HOST ?=
TUNNEL_USER ?=
TUNNEL_SSH_PORT ?= 22

K8S_MANIFEST ?= k8s/app-demo.yaml
K8S_NAMESPACE ?= demo

.PHONY: up down init plan apply destroy kubeconfig deploy-app status doctor tunnel fmt fmt-check lint validate test-unit test

up:
	@echo "Iniciando MiniStack..."
	@if $(DOCKER) inspect $(MINISTACK_NAME) >/dev/null 2>&1; then \
		img=$$($(DOCKER) inspect -f '{{.Config.Image}}' $(MINISTACK_NAME)); \
		if [ "$$img" != "$(MINISTACK_IMAGE)" ]; then \
			echo "Erro: o container '$(MINISTACK_NAME)' usa a imagem $$img, mas o projeto espera $(MINISTACK_IMAGE)."; \
			echo "Rode 'make down' e depois 'make up' (com 'make destroy' antes, se houver recursos)."; \
			exit 1; \
		fi; \
		if [ "$$($(DOCKER) inspect -f '{{.State.Running}}' $(MINISTACK_NAME))" = "true" ]; then \
			echo "MiniStack ja esta em execucao."; \
		else \
			$(DOCKER) start $(MINISTACK_NAME) >/dev/null; \
			echo "MiniStack iniciado."; \
		fi; \
	else \
		$(DOCKER) run -d \
			-p 127.0.0.1:$(MINISTACK_PORT):4566 \
			-v /var/run/docker.sock:/var/run/docker.sock \
			--name $(MINISTACK_NAME) \
			$(MINISTACK_IMAGE); \
	fi

down:
	@echo "Parando MiniStack..."
	@$(DOCKER) rm -f $(MINISTACK_NAME) >/dev/null 2>&1 || true

init:
	terraform -chdir=$(ENV_DIR) init

plan:
	terraform -chdir=$(ENV_DIR) plan

apply:
	terraform -chdir=$(ENV_DIR) apply -auto-approve

destroy:
	terraform -chdir=$(ENV_DIR) destroy -auto-approve

kubeconfig:
	@set -eu; \
	command -v kubectl >/dev/null 2>&1 || { echo "Erro: kubectl nao encontrado. Veja README > Pre-requisitos (instalacao com checksum)."; exit 1; }; \
	container="$(K3S_CONTAINER)"; \
	if [ -z "$$container" ]; then \
		container=$$(DOCKER="$(DOCKER)" bash scripts/k3s-container.sh "$(CLUSTER_NAME)" "$(AWS_REGION)") || exit 1; \
	fi; \
	if [ "$$($(DOCKER) inspect -f '{{.State.Running}}' "$$container" 2>/dev/null)" != "true" ]; then \
		echo "Erro: container $$container nao esta em execucao."; \
		exit 1; \
	fi; \
	port=$$($(DOCKER) port "$$container" 6443/tcp 2>/dev/null | head -n1 | sed 's/.*://'); \
	port=$${port:-$(K3S_API_PORT)}; \
	echo "Container: $$container (API em 127.0.0.1:$$port)"; \
	tmp=$$(mktemp); \
	trap 'rm -f "$$tmp"' EXIT; \
	$(DOCKER) exec "$$container" cat /etc/rancher/k3s/k3s.yaml > "$$tmp"; \
	test -s "$$tmp"; \
	sed -i -E "s#(server:[[:space:]]*\"?https://)[^\"[:space:],}]+#\1127.0.0.1:$$port#" "$$tmp"; \
	current=$$(kubectl --kubeconfig "$$tmp" config current-context); \
	if [ "$$current" != "$(KUBE_CONTEXT)" ]; then \
		kubectl --kubeconfig "$$tmp" config rename-context "$$current" "$(KUBE_CONTEXT)" >/dev/null; \
	fi; \
	install -d -m 700 $(KUBE_OWNER_OPT) "$(dir $(KUBECONFIG_FILE))"; \
	install -m 600 $(KUBE_OWNER_OPT) "$$tmp" "$(KUBECONFIG_FILE)"; \
	echo "Kubeconfig criado em: $(KUBECONFIG_FILE)"; \
	echo "Contexto: $(KUBE_CONTEXT)"; \
	echo "API Server: https://127.0.0.1:$$port"

deploy-app:
	@command -v kubectl >/dev/null 2>&1 || { echo "Erro: kubectl nao encontrado. Veja README > Pre-requisitos."; exit 1; }
	@test -f "$(KUBECONFIG_FILE)" || \
		(echo "Erro: kubeconfig nao encontrado. Execute 'make kubeconfig' primeiro." && exit 1)
	@test -f "$(K8S_MANIFEST)" || \
		(echo "Erro: manifesto $(K8S_MANIFEST) nao encontrado." && exit 1)
	kubectl --kubeconfig "$(KUBECONFIG_FILE)" apply -f "$(K8S_MANIFEST)"
	kubectl --kubeconfig "$(KUBECONFIG_FILE)" \
		rollout status deployment/demo-app \
		--namespace "$(K8S_NAMESPACE)" \
		--timeout=120s

status:
	@command -v kubectl >/dev/null 2>&1 || { echo "Erro: kubectl nao encontrado. Veja README > Pre-requisitos."; exit 1; }
	@test -f "$(KUBECONFIG_FILE)" || \
		(echo "Erro: kubeconfig nao encontrado. Execute 'make kubeconfig' primeiro." && exit 1)
	@echo "=== Kubernetes Nodes ==="
	kubectl --kubeconfig "$(KUBECONFIG_FILE)" get nodes -o wide
	@echo
	@echo "=== Demo Workload ==="
	kubectl --kubeconfig "$(KUBECONFIG_FILE)" \
		get deployment,pods,service \
		--namespace "$(K8S_NAMESPACE)"

doctor:
	@env DOCKER="$(DOCKER)" MINISTACK_NAME="$(MINISTACK_NAME)" MINISTACK_IMAGE="$(MINISTACK_IMAGE)" \
		MINISTACK_PORT="$(MINISTACK_PORT)" AWS_REGION="$(AWS_REGION)" CLUSTER_NAME="$(CLUSTER_NAME)" \
		K3S_API_PORT="$(K3S_API_PORT)" KUBECONFIG_FILE="$(KUBECONFIG_FILE)" ENV_DIR="$(ENV_DIR)" \
		bash scripts/doctor.sh

tunnel:
	@test -n "$(TUNNEL_HOST)" || { echo "Defina TUNNEL_HOST (ex.: make tunnel TUNNEL_HOST=meu-servidor) ou crie local.mk a partir de local.mk.example."; exit 1; }
	ssh -N -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 \
		-p $(TUNNEL_SSH_PORT) \
		-L 127.0.0.1:$(K3S_API_PORT):127.0.0.1:$(K3S_API_PORT) \
		$(if $(TUNNEL_USER),$(TUNNEL_USER)@)$(TUNNEL_HOST)

fmt:
	terraform fmt -recursive

fmt-check:
	terraform fmt -check -recursive

lint:
	tflint --init
	tflint --recursive
	trivy config .

validate:
	terraform -chdir=$(ENV_DIR) init -backend=false
	terraform -chdir=$(ENV_DIR) validate

test-unit:
	terraform -chdir=modules/vpc init -backend=false -input=false -lockfile=readonly
	terraform -chdir=modules/vpc test
	terraform -chdir=modules/eks init -backend=false -input=false -lockfile=readonly
	terraform -chdir=modules/eks test

test: fmt-check lint validate test-unit
