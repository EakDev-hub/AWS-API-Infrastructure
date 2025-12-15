# AWS API Infrastructure Makefile

.PHONY: help init plan deploy destroy output clean validate format

# Default target
help:
	@echo "AWS API Infrastructure Management"
	@echo ""
	@echo "Available targets:"
	@echo "  init      - Initialize Terraform backend"
	@echo "  validate  - Validate Terraform configuration"
	@echo "  format    - Format Terraform files"
	@echo "  plan      - Plan the deployment"
	@echo "  deploy    - Deploy the infrastructure"
	@echo "  output    - Show deployment outputs"
	@echo "  destroy   - Destroy the infrastructure"
	@echo "  clean     - Clean temporary files"
	@echo ""
	@echo "Prerequisites:"
	@echo "  - AWS CLI configured"
	@echo "  - Terraform installed"
	@echo "  - backend.conf configured"
	@echo "  - terraform.tfvars configured"

# Initialize Terraform
init:
	@echo "Initializing Terraform..."
	cd terraform && terraform init -backend-config=backend.conf

# Validate Terraform configuration
validate: init
	@echo "Validating Terraform configuration..."
	cd terraform && terraform validate

# Format Terraform files
format:
	@echo "Formatting Terraform files..."
	cd terraform && terraform fmt -recursive

# Plan deployment
plan: validate
	@echo "Planning deployment..."
	cd terraform && terraform plan -out=tfplan

# Deploy infrastructure
deploy: plan
	@echo "Deploying infrastructure..."
	cd terraform && terraform apply tfplan
	@echo ""
	@echo "Deployment completed! Connection information:"
	@make output

# Show outputs
output:
	@echo "Retrieving connection information..."
	cd terraform && terraform output connection_info

# Destroy infrastructure
destroy:
	@echo "WARNING: This will destroy all infrastructure!"
	@read -p "Are you sure? Type 'yes' to continue: " confirm && [ "$$confirm" = "yes" ]
	cd terraform && terraform destroy

# Clean temporary files
clean:
	@echo "Cleaning temporary files..."
	cd terraform && rm -f tfplan .terraform.lock.hcl
	cd terraform && rm -rf .terraform/

# Check prerequisites
check-prereqs:
	@echo "Checking prerequisites..."
	@command -v aws >/dev/null 2>&1 || { echo "AWS CLI not found. Please install it."; exit 1; }
	@command -v terraform >/dev/null 2>&1 || { echo "Terraform not found. Please install it."; exit 1; }
	@aws sts get-caller-identity >/dev/null 2>&1 || { echo "AWS credentials not configured."; exit 1; }
	@test -f terraform/backend.conf || { echo "backend.conf not found. Copy from backend.conf.example"; exit 1; }
	@echo "Prerequisites check passed!"

# Full deployment with checks
full-deploy: check-prereqs format validate deploy

# Development workflow
dev: format validate plan