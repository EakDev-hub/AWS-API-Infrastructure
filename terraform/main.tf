# AWS API Infrastructure - Main Configuration
terraform {
  required_version = ">= 1.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    # Backend configuration will be provided via backend config file
    # terraform init -backend-config=backend.conf
  }
}

# Configure the AWS Provider
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

# Data sources for availability zones
data "aws_availability_zones" "available" {
  state = "available"
}

# VPC Module
module "vpc" {
  source = "./modules/vpc"

  project_name        = var.project_name
  environment         = var.environment
  vpc_cidr           = var.vpc_cidr
  availability_zones = data.aws_availability_zones.available.names
  
  tags = var.tags
}

# IAM Module
module "iam" {
  source = "./modules/iam"

  project_name = var.project_name
  environment  = var.environment
  
  tags = var.tags
}

# RDS Module
module "rds" {
  source = "./modules/rds"

  project_name           = var.project_name
  environment           = var.environment
  vpc_id                = module.vpc.vpc_id
  private_subnet_ids    = module.vpc.private_subnet_ids
  db_instance_class     = var.db_instance_class
  db_allocated_storage  = var.db_allocated_storage
  db_name              = var.db_name
  db_username          = var.db_username
  
  tags = var.tags
}

# EC2 and Auto Scaling Module
module "ec2" {
  source = "./modules/ec2"

  project_name           = var.project_name
  environment           = var.environment
  vpc_id                = module.vpc.vpc_id
  public_subnet_ids     = module.vpc.public_subnet_ids
  private_subnet_ids    = module.vpc.private_subnet_ids
  instance_type         = var.instance_type
  min_size             = var.asg_min_size
  max_size             = var.asg_max_size
  desired_capacity     = var.asg_desired_capacity
  
  # IAM instance profile
  instance_profile_name = module.iam.ec2_instance_profile_name
  
  # Database connection info
  db_endpoint = module.rds.db_endpoint
  db_name     = var.db_name
  db_username = var.db_username
  db_password_secret_arn = module.rds.db_password_secret_arn
  
  tags = var.tags
}

# API Gateway Module
module "api_gateway" {
  source = "./modules/api-gateway"

  project_name              = var.project_name
  environment              = var.environment
  load_balancer_dns_name   = module.ec2.load_balancer_dns_name
  load_balancer_zone_id    = module.ec2.load_balancer_zone_id
  
  tags = var.tags
}