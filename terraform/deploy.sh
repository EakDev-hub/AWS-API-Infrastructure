#!/bin/bash

# AWS API Infrastructure Deployment Script

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if required files exist
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    if [ ! -f "backend.conf" ]; then
        print_error "backend.conf not found. Please copy backend.conf.example to backend.conf and update with your values."
        exit 1
    fi
    
    if [ ! -f "terraform.tfvars" ]; then
        print_warning "terraform.tfvars not found. Using default values from variables.tf"
        print_warning "Consider copying terraform.tfvars.example to terraform.tfvars and customizing values."
    fi
    
    # Check if AWS CLI is configured
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS CLI is not configured or credentials are invalid."
        print_error "Please run 'aws configure' or set up your AWS credentials."
        exit 1
    fi
    
    print_status "Prerequisites check completed."
}

# Initialize Terraform
init_terraform() {
    print_status "Initializing Terraform..."
    terraform init -backend-config=backend.conf
}

# Plan Terraform deployment
plan_terraform() {
    print_status "Planning Terraform deployment..."
    terraform plan -out=tfplan
}

# Apply Terraform deployment
apply_terraform() {
    print_status "Applying Terraform deployment..."
    terraform apply tfplan
    
    print_status "Deployment completed successfully!"
    print_status "Retrieving connection information..."
    terraform output connection_info
}

# Destroy infrastructure
destroy_terraform() {
    print_warning "This will destroy all infrastructure resources!"
    read -p "Are you sure you want to continue? (yes/no): " confirm
    
    if [ "$confirm" = "yes" ]; then
        print_status "Destroying infrastructure..."
        terraform destroy -auto-approve
        print_status "Infrastructure destroyed successfully."
    else
        print_status "Destroy operation cancelled."
    fi
}

# Main script logic
case "${1:-deploy}" in
    "init")
        check_prerequisites
        init_terraform
        ;;
    "plan")
        check_prerequisites
        init_terraform
        plan_terraform
        ;;
    "deploy")
        check_prerequisites
        init_terraform
        plan_terraform
        apply_terraform
        ;;
    "destroy")
        destroy_terraform
        ;;
    "output")
        terraform output connection_info
        ;;
    *)
        echo "Usage: $0 {init|plan|deploy|destroy|output}"
        echo ""
        echo "Commands:"
        echo "  init    - Initialize Terraform backend"
        echo "  plan    - Plan the deployment"
        echo "  deploy  - Deploy the infrastructure (default)"
        echo "  destroy - Destroy the infrastructure"
        echo "  output  - Show connection information"
        exit 1
        ;;
esac