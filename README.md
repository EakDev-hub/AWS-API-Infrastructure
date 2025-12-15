# AWS API Infrastructure

A complete Infrastructure-as-Code (IaC) solution that provisions a scalable AWS API service architecture with EC2 instances, API Gateway, PostgreSQL database, and AWS Bedrock integration.

## Architecture Overview

This infrastructure creates a three-tier architecture:

- **Presentation Layer**: API Gateway for external access and request routing
- **Application Layer**: EC2 instances running the API service behind a load balancer
- **Data Layer**: RDS PostgreSQL for persistent storage and AWS Bedrock for AI services

## Features

- ✅ **Scalable EC2 Infrastructure** with Auto Scaling Groups
- ✅ **Managed PostgreSQL Database** with automated backups and encryption
- ✅ **API Gateway** with rate limiting, CORS, and authentication
- ✅ **AWS Bedrock Integration** for AI/ML capabilities
- ✅ **VPC with Public/Private Subnets** for security isolation
- ✅ **Application Load Balancer** with health checks
- ✅ **CloudWatch Monitoring** and logging
- ✅ **IAM Roles** following least privilege principle
- ✅ **Secrets Management** for database credentials

## Prerequisites

Before deploying this infrastructure, ensure you have:

1. **AWS Account** with appropriate permissions
2. **AWS CLI** configured with credentials
3. **Terraform** >= 1.0 installed
4. **S3 Bucket** for Terraform state storage
5. **DynamoDB Table** for Terraform state locking

### AWS Permissions Required

Your AWS user/role needs the following permissions:
- EC2 (VPC, instances, security groups, load balancers)
- RDS (database instances, subnet groups, parameter groups)
- API Gateway (REST APIs, deployments, stages)
- IAM (roles, policies, instance profiles)
- CloudWatch (logs, metrics, alarms)
- Secrets Manager (secrets creation and access)
- Bedrock (model access and invocation)

## Quick Start

### 1. Clone and Setup

```bash
git clone <repository-url>
cd aws-api-infrastructure
```

### 2. Configure Backend

Copy the backend configuration example and update with your values:

```bash
cd terraform
cp backend.conf.example backend.conf
```

Edit `backend.conf`:
```hcl
bucket         = "your-terraform-state-bucket"
key            = "aws-api-infrastructure/terraform.tfstate"
region         = "us-east-1"
dynamodb_table = "terraform-state-lock"
encrypt        = true
```

### 3. Configure Variables

Copy the variables example and customize:

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:
```hcl
aws_region   = "us-east-1"
project_name = "my-api-project"
environment  = "dev"

# Customize other variables as needed
vpc_cidr = "10.0.0.0/16"
instance_type = "t3.medium"
db_instance_class = "db.t3.micro"
```

### 4. Deploy Infrastructure

Make the deployment script executable and run:

```bash
chmod +x deploy.sh
./deploy.sh deploy
```

Or deploy manually:

```bash
terraform init -backend-config=backend.conf
terraform plan
terraform apply
```

### 5. Get Connection Information

After deployment, retrieve the connection details:

```bash
./deploy.sh output
# or
terraform output connection_info
```

## API Endpoints

Once deployed, your API service will be available at the API Gateway URL with these endpoints:

- `GET /` - Service information and available endpoints
- `GET /health` - Health check endpoint
- `POST /api/ai/generate` - AI text generation using Bedrock
- `GET /api/data` - Database connectivity test

### Example API Usage

```bash
# Health check
curl https://your-api-gateway-url/health

# AI generation
curl -X POST https://your-api-gateway-url/api/ai/generate \
  -H "Content-Type: application/json" \
  -d '{"prompt": "Explain quantum computing", "maxTokens": 200}'

# Database test
curl https://your-api-gateway-url/api/data
```

## Configuration

### Environment Variables

The API service uses these environment variables (automatically configured):

- `DB_ENDPOINT` - PostgreSQL database endpoint
- `DB_NAME` - Database name
- `DB_USERNAME` - Database username
- `DB_PASSWORD_SECRET_ARN` - ARN of the secret containing database password
- `AWS_REGION` - AWS region for Bedrock and other services

### Scaling Configuration

Auto Scaling is configured with:
- **Min instances**: 2
- **Max instances**: 10
- **Scale up**: CPU > 70% for 2 periods
- **Scale down**: CPU < 20% for 2 periods

### Security Features

- **VPC Isolation**: Resources deployed in private subnets
- **Security Groups**: Restrictive firewall rules
- **Encryption**: Data encrypted at rest and in transit
- **IAM Roles**: Least privilege access
- **Secrets Management**: Database credentials stored securely

## Monitoring and Logging

### CloudWatch Metrics

The infrastructure automatically collects:
- EC2 instance metrics (CPU, memory, disk)
- Application Load Balancer metrics
- RDS database metrics
- API Gateway metrics
- Custom application metrics

### Log Aggregation

Logs are centralized in CloudWatch:
- `/aws/ec2/{project-name}-{environment}` - Application logs
- `/aws/apigateway/{project-name}-{environment}` - API Gateway logs
- `/aws/rds/instance/{db-identifier}/postgresql` - Database logs

### Alarms

Pre-configured alarms for:
- High CPU utilization (triggers scaling)
- Low CPU utilization (triggers scale-down)
- API Gateway 4XX/5XX errors
- Database connection failures

## Customization

### Adding New API Endpoints

1. Modify `terraform/modules/ec2/user_data.sh`
2. Add new routes to the Express.js application
3. Redeploy the infrastructure

### Changing Instance Types

Update `terraform.tfvars`:
```hcl
instance_type = "t3.large"        # For more CPU/memory
db_instance_class = "db.r6g.large" # For better database performance
```

### Adding Additional Security

1. **WAF Integration**: Add AWS WAF to API Gateway
2. **VPN Access**: Set up VPN for private access
3. **Certificate Manager**: Add custom SSL certificates

## Troubleshooting

### Common Issues

1. **Deployment Fails**
   - Check AWS credentials and permissions
   - Verify S3 bucket and DynamoDB table exist
   - Ensure region consistency across configuration

2. **API Service Not Responding**
   - Check EC2 instance logs: `aws logs tail /aws/ec2/{project-name}-{environment}`
   - Verify security group rules
   - Check target group health in Load Balancer

3. **Database Connection Issues**
   - Verify RDS security group allows EC2 access
   - Check database credentials in Secrets Manager
   - Ensure database is in available state

4. **Bedrock Access Denied**
   - Verify IAM role has Bedrock permissions
   - Check if Bedrock is available in your region
   - Ensure model access is granted in Bedrock console

### Debugging Commands

```bash
# Check EC2 instance status
aws ec2 describe-instances --filters "Name=tag:Project,Values=your-project-name"

# View application logs
aws logs tail /aws/ec2/your-project-name-dev --follow

# Check RDS status
aws rds describe-db-instances --db-instance-identifier your-project-name-dev-db

# Test API Gateway
curl -v https://your-api-gateway-url/health
```

## Cleanup

To destroy all infrastructure:

```bash
./deploy.sh destroy
```

Or manually:

```bash
terraform destroy
```

**Warning**: This will permanently delete all resources and data. Ensure you have backups if needed.

## Cost Optimization

### Development Environment
- Use `t3.micro` instances
- Use `db.t3.micro` for RDS
- Set lower auto-scaling limits

### Production Environment
- Use `t3.medium` or larger instances
- Use `db.r6g.large` or appropriate RDS instance
- Enable RDS Multi-AZ for high availability
- Consider Reserved Instances for cost savings

## Security Best Practices

1. **Network Security**
   - Keep databases in private subnets
   - Use security groups instead of NACLs where possible
   - Regularly review and audit security group rules

2. **Access Management**
   - Use IAM roles instead of access keys
   - Follow principle of least privilege
   - Regularly rotate secrets and credentials

3. **Data Protection**
   - Enable encryption at rest for all data stores
   - Use HTTPS/TLS for all communications
   - Implement proper backup and recovery procedures

4. **Monitoring**
   - Enable CloudTrail for API auditing
   - Set up alerting for security events
   - Regularly review access logs

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For issues and questions:
1. Check the troubleshooting section
2. Review AWS documentation
3. Open an issue in the repository
4. Contact the development team