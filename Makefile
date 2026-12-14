.PHONY: all install build generate init format validate docs validor

all: build init format validate docs
	@echo "Cleaning up initialization files..."
	@rm -rf .terraform
	@rm -f terraform.tfstate
	@rm -f terraform.tfstate.backup
	@rm -f .terraform.lock.hcl

TEST_ARGS := $(if $(skip-destroy),-skip-destroy=$(skip-destroy)) \
             $(if $(exception),-exception=$(exception)) \
             $(if $(example),-example=$(example)) \
             $(if $(local),-local=$(local))

# Tests run with validor's runner, built from the validor module itself, so this
# repository has no Go code. CI sets VALIDOR_VERSION centrally (validate.yml in
# terraform-azure-workflows); this default only applies to local runs.
VALIDOR_VERSION ?= v1.21.0
VALIDOR = $(shell go env GOPATH)/bin/validor-$(VALIDOR_VERSION).test

validor:
	go mod download github.com/cloudnationhq/az-cn-go-validor@$(VALIDOR_VERSION)
	mkdir -p "$(dir $(VALIDOR))"
	go test -C "$$(go env GOMODCACHE)/github.com/cloudnationhq/az-cn-go-validor@$(VALIDOR_VERSION)/runner" \
		-tags validor_runner -c -o "$(VALIDOR)" .

test: validor
	"$(VALIDOR)" -mode single -test.timeout 60m $(TEST_ARGS)

test-sequential: validor
	"$(VALIDOR)" -mode sequential -test.timeout 60m $(TEST_ARGS)

test-parallel: validor
	"$(VALIDOR)" -mode parallel -test.timeout 60m $(TEST_ARGS)

test-local: validor
	"$(VALIDOR)" -mode local -test.timeout 60m $(TEST_ARGS)

install:
	@command -v terraform >/dev/null 2>&1 || go install github.com/hashicorp/terraform@v1.2.5
	@command -v terraform-docs >/dev/null 2>&1 || go install github.com/terraform-docs/terraform-docs@latest

build: install generate

generate:
	@go run main.go

init:
	@terraform init -input=false

format:
	@terraform fmt

validate:
	@terraform fmt --check
	@terraform validate -no-color

docs:
	@terraform-docs markdown document --output-file README.md --output-mode inject . --hide modules

