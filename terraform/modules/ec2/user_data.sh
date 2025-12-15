#!/bin/bash

# User Data Script for API Service EC2 Instances

# Update system
yum update -y

# Install Node.js 18
curl -fsSL https://rpm.nodesource.com/setup_18.x | bash -
yum install -y nodejs

# Install CloudWatch agent
yum install -y amazon-cloudwatch-agent

# Install PostgreSQL client
yum install -y postgresql15

# Create application directory
mkdir -p /opt/api-service
cd /opt/api-service

# Create package.json
cat > package.json << 'EOF'
{
  "name": "aws-api-service",
  "version": "1.0.0",
  "description": "AWS API Service with Bedrock integration",
  "main": "server.js",
  "scripts": {
    "start": "node server.js",
    "dev": "nodemon server.js"
  },
  "dependencies": {
    "express": "^4.18.2",
    "pg": "^8.11.3",
    "aws-sdk": "^2.1467.0",
    "@aws-sdk/client-bedrock-runtime": "^3.441.0",
    "@aws-sdk/client-secrets-manager": "^3.441.0",
    "winston": "^3.11.0",
    "helmet": "^7.1.0",
    "cors": "^2.8.5",
    "dotenv": "^16.3.1"
  }
}
EOF

# Install dependencies
npm install

# Create main server file
cat > server.js << 'EOF'
const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const winston = require('winston');
const { Pool } = require('pg');
const { BedrockRuntimeClient, InvokeModelCommand } = require('@aws-sdk/client-bedrock-runtime');
const { SecretsManagerClient, GetSecretValueCommand } = require('@aws-sdk/client-secrets-manager');

// Configure logger
const logger = winston.createLogger({
  level: 'info',
  format: winston.format.combine(
    winston.format.timestamp(),
    winston.format.json()
  ),
  transports: [
    new winston.transports.Console(),
    new winston.transports.File({ filename: '/var/log/api-service.log' })
  ]
});

const app = express();
const port = process.env.PORT || 3000;

// Middleware
app.use(helmet());
app.use(cors());
app.use(express.json({ limit: '10mb' }));

// Environment variables
const DB_ENDPOINT = '${db_endpoint}';
const DB_NAME = '${db_name}';
const DB_USERNAME = '${db_username}';
const DB_PASSWORD_SECRET_ARN = '${db_password_secret_arn}';
const AWS_REGION = '${aws_region}';

// AWS clients
const secretsClient = new SecretsManagerClient({ region: AWS_REGION });
const bedrockClient = new BedrockRuntimeClient({ region: AWS_REGION });

let dbPool;

// Initialize database connection
async function initializeDatabase() {
  try {
    // Get database password from Secrets Manager
    const secretCommand = new GetSecretValueCommand({
      SecretId: DB_PASSWORD_SECRET_ARN
    });
    const secretResponse = await secretsClient.send(secretCommand);
    const secret = JSON.parse(secretResponse.SecretString);

    // Create database connection pool
    dbPool = new Pool({
      host: DB_ENDPOINT.split(':')[0],
      port: 5432,
      database: DB_NAME,
      user: DB_USERNAME,
      password: secret.password,
      max: 20,
      idleTimeoutMillis: 30000,
      connectionTimeoutMillis: 2000,
    });

    // Test connection
    const client = await dbPool.connect();
    await client.query('SELECT NOW()');
    client.release();

    logger.info('Database connection established successfully');
  } catch (error) {
    logger.error('Failed to initialize database connection:', error);
    process.exit(1);
  }
}

// Health check endpoint
app.get('/health', (req, res) => {
  res.status(200).json({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    service: 'aws-api-service'
  });
});

// Root endpoint
app.get('/', (req, res) => {
  res.json({
    message: 'AWS API Service with Bedrock Integration',
    version: '1.0.0',
    endpoints: {
      health: '/health',
      ai: '/api/ai/generate',
      data: '/api/data'
    }
  });
});

// AI generation endpoint using Bedrock
app.post('/api/ai/generate', async (req, res) => {
  try {
    const { prompt, maxTokens = 100 } = req.body;

    if (!prompt) {
      return res.status(400).json({ error: 'Prompt is required' });
    }

    const modelId = 'anthropic.claude-3-haiku-20240307-v1:0';
    const payload = {
      anthropic_version: "bedrock-2023-05-31",
      max_tokens: maxTokens,
      messages: [
        {
          role: "user",
          content: prompt
        }
      ]
    };

    const command = new InvokeModelCommand({
      modelId: modelId,
      body: JSON.stringify(payload),
      contentType: 'application/json',
      accept: 'application/json'
    });

    const response = await bedrockClient.send(command);
    const responseBody = JSON.parse(new TextDecoder().decode(response.body));

    logger.info('AI generation request processed', { prompt: prompt.substring(0, 100) });

    res.json({
      response: responseBody.content[0].text,
      model: modelId,
      timestamp: new Date().toISOString()
    });
  } catch (error) {
    logger.error('AI generation error:', error);
    res.status(500).json({ error: 'Failed to generate AI response' });
  }
});

// Data endpoint (example database interaction)
app.get('/api/data', async (req, res) => {
  try {
    const client = await dbPool.connect();
    const result = await client.query('SELECT NOW() as current_time, version() as db_version');
    client.release();

    res.json({
      data: result.rows[0],
      timestamp: new Date().toISOString()
    });
  } catch (error) {
    logger.error('Database query error:', error);
    res.status(500).json({ error: 'Database query failed' });
  }
});

// Error handling middleware
app.use((error, req, res, next) => {
  logger.error('Unhandled error:', error);
  res.status(500).json({ error: 'Internal server error' });
});

// Start server
async function startServer() {
  await initializeDatabase();
  
  app.listen(port, () => {
    logger.info(`Server running on port ${port}`);
  });
}

startServer().catch(error => {
  logger.error('Failed to start server:', error);
  process.exit(1);
});
EOF

# Create systemd service
cat > /etc/systemd/system/api-service.service << 'EOF'
[Unit]
Description=AWS API Service
After=network.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=/opt/api-service
ExecStart=/usr/bin/node server.js
Restart=always
RestartSec=10
Environment=NODE_ENV=production

[Install]
WantedBy=multi-user.target
EOF

# Set permissions
chown -R ec2-user:ec2-user /opt/api-service
chmod +x /opt/api-service/server.js

# Enable and start service
systemctl daemon-reload
systemctl enable api-service
systemctl start api-service

# Configure CloudWatch agent
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json << 'EOF'
{
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/api-service.log",
            "log_group_name": "/aws/ec2/${project_name}-${environment}",
            "log_stream_name": "{instance_id}/api-service.log"
          }
        ]
      }
    }
  },
  "metrics": {
    "namespace": "${project_name}/${environment}",
    "metrics_collected": {
      "cpu": {
        "measurement": ["cpu_usage_idle", "cpu_usage_iowait", "cpu_usage_user", "cpu_usage_system"],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": ["used_percent"],
        "metrics_collection_interval": 60,
        "resources": ["*"]
      },
      "mem": {
        "measurement": ["mem_used_percent"],
        "metrics_collection_interval": 60
      }
    }
  }
}
EOF

# Start CloudWatch agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json \
  -s

logger "User data script completed successfully"