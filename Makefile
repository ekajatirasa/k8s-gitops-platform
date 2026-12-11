.DEFAULT_GOAL := help
CLUSTER ?= platform
CHART := charts/generic-service

.PHONY: help up down test lint template

help: ## Show available targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

up: ## Create a local k3d cluster with Argo CD, monitoring and both apps
	CLUSTER=$(CLUSTER) ./scripts/bootstrap.sh

down: ## Delete the local cluster
	k3d cluster delete $(CLUSTER)

test: ## Run application tests
	cd apps/orders-api && npm ci && npm test
	cd apps/catalog-api && dotnet build -c Release -warnaserror

lint: ## Lint chart, YAML and workflows
	helm lint $(CHART) -f $(CHART)/ci/test-values.yaml --strict
	yamllint -c .yamllint.yml .
	actionlint

template: ## Render every service/environment and validate with kubeconform
	@for values in gitops/apps/*/*/values.yaml; do \
		env=$$(basename $$(dirname $$(dirname $$values))); svc=$$(basename $$(dirname $$values)); \
		echo "--- $$env/$$svc"; \
		helm template $$svc $(CHART) -n $$env -f $$values | kubeconform -strict -summary -ignore-missing-schemas; \
	done
