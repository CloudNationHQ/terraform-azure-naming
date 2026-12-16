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
# repository has no Go code and no validor version to maintain. CI sets VALIDOR_VERSION
# once (validate.yml in terraform-azure-workflows); local runs use validor's latest
# release, or pin one with: make test VALIDOR_VERSION=vX.Y.Z
# Pass any other runner flag with ARGS, e.g.: make test ARGS="-namespace foo"
VALIDOR_MODULE = github.com/cloudnationhq/az-cn-go-validor
VALIDOR = $(shell go env GOPATH)/bin/validor.test

validor:
	@v="$(VALIDOR_VERSION)"; \
	[ -n "$$v" ] || v=$$(go list -m -f '{{.Version}}' $(VALIDOR_MODULE)@latest) || exit 1; \
	echo "validor $$v"; \
	go mod download $(VALIDOR_MODULE)@$$v && \
	mkdir -p "$(dir $(VALIDOR))" && \
	go test -C "$$(go env GOMODCACHE)/$(VALIDOR_MODULE)@$$v/runner" -tags validor_runner -c -o "$(VALIDOR)" .

test: validor
	"$(VALIDOR)" -mode single -test.timeout 60m $(TEST_ARGS) $(ARGS)

test-sequential: validor
	"$(VALIDOR)" -mode sequential -test.timeout 60m $(TEST_ARGS) $(ARGS)

test-parallel: validor
	"$(VALIDOR)" -mode parallel -test.timeout 60m $(TEST_ARGS) $(ARGS)

test-local: validor
	"$(VALIDOR)" -mode local -test.timeout 60m $(TEST_ARGS) $(ARGS)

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

