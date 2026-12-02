#!/usr/bin/env bash
# ==============================================================================
# TaskManager Single-Command Automated AWS Deployment Script
# 
# Re-provisions:
#  1. ECR Repositories (if not present) and pushes images
#  2. Security Group 'taskmanager-sg' (ports 22, 80, 5000, 3000)
#  3. Key Pair 'taskManager' (from local taskManager.pem or creates new)
#  4. EC2 Instance 'taskmanager-server' (t3.micro, 8GB gp3)
#  5. Configures Docker, Docker Compose, AWS CLI on the instance
#  6. Pulls ECR images & boots containers (Postgres, Backend, Frontend)
#  7. Runs DB migrations, seeds test data, restores database backup
# ==============================================================================

set -eu

REGION="ap-south-1"
INSTANCE_NAME="taskmanager-server"
SG_NAME="taskmanager-sg"
KEY_NAME="taskManager"
INSTANCE_TYPE="t3.micro"

# Robust directory resolution working across sh and bash
SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT_DIR="$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)"
PEM_PATH="${ROOT_DIR}/taskManager.pem"

echo "=========================================================="
echo "🚀 Starting 1-Click AWS Deployment for TaskManager"
echo "=========================================================="

# 1. AWS Identity Check
echo "🔍 Checking AWS caller identity..."
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query "Account" --output text)
echo "   Account ID: ${AWS_ACCOUNT_ID}"
echo "   Region:     ${REGION}"

# 2. Get Default VPC & Subnet
echo "🔍 Locating default VPC and Subnet..."
VPC_ID=$(aws ec2 describe-vpcs --region "${REGION}" --filters "Name=isDefault,Values=true" --query "Vpcs[0].VpcId" --output text 2>/dev/null || true)
if [ "${VPC_ID}" = "None" ] || [ -z "${VPC_ID}" ]; then
  echo "❌ Error: Default VPC not found in ${REGION}."
  exit 1
fi
SUBNET_ID=$(aws ec2 describe-subnets --region "${REGION}" --filters "Name=vpc-id,Values=${VPC_ID}" --query "Subnets[0].SubnetId" --output text 2>/dev/null || true)
echo "   VPC ID:    ${VPC_ID}"
echo "   Subnet ID: ${SUBNET_ID}"

# 3. Security Group
echo "🛡️  Checking Security Group '${SG_NAME}'..."
SG_ID=$(aws ec2 describe-security-groups --region "${REGION}" --filters "Name=group-name,Values=${SG_NAME}" "Name=vpc-id,Values=${VPC_ID}" --query "SecurityGroups[0].GroupId" --output text 2>/dev/null || true)

if [ "${SG_ID}" = "None" ] || [ -z "${SG_ID}" ]; then
  echo "   Creating '${SG_NAME}'..."
  SG_ID=$(aws ec2 create-security-group \
    --group-name "${SG_NAME}" \
    --description "Security group for Task Manager app" \
    --vpc-id "${VPC_ID}" \
    --region "${REGION}" \
    --query "GroupId" --output text)

  echo "   Authorizing Inbound Ports (22, 80, 5000, 3000)..."
  aws ec2 authorize-security-group-ingress --group-id "${SG_ID}" --protocol tcp --port 22 --cidr 0.0.0.0/0 --region "${REGION}" >/dev/null
  aws ec2 authorize-security-group-ingress --group-id "${SG_ID}" --protocol tcp --port 80 --cidr 0.0.0.0/0 --region "${REGION}" >/dev/null
  aws ec2 authorize-security-group-ingress --group-id "${SG_ID}" --protocol tcp --port 5000 --cidr 0.0.0.0/0 --region "${REGION}" >/dev/null
  aws ec2 authorize-security-group-ingress --group-id "${SG_ID}" --protocol tcp --port 3000 --cidr 0.0.0.0/0 --region "${REGION}" >/dev/null
fi
echo "   Security Group ID: ${SG_ID}"

# 4. Key Pair
echo "🔑 Verifying SSH Key Pair '${KEY_NAME}'..."
KEY_EXISTS=$(aws ec2 describe-key-pairs --region "${REGION}" --key-names "${KEY_NAME}" --query "KeyPairs[0].KeyName" --output text 2>/dev/null || true)

if [ "${KEY_EXISTS}" = "None" ] || [ -z "${KEY_EXISTS}" ]; then
  echo "   Key pair not found in AWS. Registering key pair..."
  if [ -f "${PEM_PATH}" ]; then
    echo "   Importing public key from local ${PEM_PATH}..."
    PUB_KEY=$(ssh-keygen -y -f "${PEM_PATH}" | base64 -w 0)
    aws ec2 import-key-pair --key-name "${KEY_NAME}" --public-key-material "${PUB_KEY}" --region "${REGION}" >/dev/null
    echo "   Key pair '${KEY_NAME}' imported successfully."
  else
    echo "   Creating new key pair in AWS..."
    aws ec2 create-key-pair --key-name "${KEY_NAME}" --region "${REGION}" --query "KeyMaterial" --output text > "${PEM_PATH}"
    chmod 400 "${PEM_PATH}"
    echo "   Saved new key to ${PEM_PATH}"
  fi
else
  echo "   Key '${KEY_NAME}' already registered in AWS."
fi

if [ ! -f "${PEM_PATH}" ]; then
  echo "⚠️  Warning: ${PEM_PATH} not found locally! Ensure you have the matching private key."
else
  chmod 400 "${PEM_PATH}"
fi

# 5. ECR Repositories & Image Build / Push
echo "📦 Verifying ECR Repositories..."
for repo in "taskmanager-backend" "taskmanager-frontend"; do
  REPO_EXISTS=$(aws ecr describe-repositories --repository-names "${repo}" --region "${REGION}" --query "repositories[0].repositoryName" --output text 2>/dev/null || true)
  if [ "${REPO_EXISTS}" = "None" ] || [ -z "${REPO_EXISTS}" ]; then
    echo "   Creating repository: ${repo}..."
    aws eccr create-repository --repository-name "${repo}" --region "${REGION}" >/dev/null
  fi
done

# Check if latest tags exist in ECR, otherwise build and push from source
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"
BACKEND_TAG=$(aws ec2 describe-images --region "${REGION}" 2>/dev/null || true) # no-op guard
BACKEND_IMAGE_EXISTS=$(aws ecr describe-images --repository-name taskmanager-backend --image-ids imageTag=latest --region "${REGION}" --query "imageDetails[0].imageDigest" --output text 2>/dev/null || true)
if [ "${BACKEND_IMAGE_EXISTS}" = "None" ] || [ -z "${BACKEND_IMAGE_EXISTS}" ]; then
  echo "   Building and pushing Backend image to ECR..."
  aws ecr get-login-password --region "${REGION}" | docker login --username AWS --password-stdin "${ECR_REGISTRY}"
  docker build -t "${ECR_REGISTRY}/taskmanager-backend:latest" "${ROOT_DIR}/backend"
  docker push "${ECR_REGISTRY}/taskmanager-backend:latest"
fi

FRONTEND_IMAGE_EXISTS=$(aws ecr describe-images --repository-name taskmanager-frontend --image-ids imageTag=latest --region "${REGION}" --query "imageDetails[0].imageDigest" --output text 2>/dev/null || true)
if [ "${FRONTEND_IMAGE_EXISTS}" = "None" ] || [ -z "${FRONTEND_IMAGE_EXISTS}" ]; then
  echo "   Building and pushing Frontend image to ECR..."
  aws ecr get-login-password --region "${REGION}" | docker login --username AWS --password-stdin "${ECR_REGISTRY}"
  docker build -t "${ECR_REGISTRY}/taskmanager-frontend:latest" "${ROOT_DIR}/frontend"
  docker push "${ECR_REGISTRY}/taskmanager-frontend:latest"
fi

# 6. Resolve Latest Ubuntu 24.04 LTS AMI
echo "🖥️  Querying Ubuntu 24.04 AMI..."
UBUNTU_AMI=$(aws ssm get-parameter --name /aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id --region "${REGION}" --query "Parameter.Value" --output text 2>/dev/null || echo "ami-0fc5120b2d80d4749")
echo "   Using AMI: ${UBUNTU_AMI}"

# 7. Check or Launch EC2 Instance
INSTANCE_ID=$(aws ec2 describe-instances --region "${REGION}" \
  --filters "Name=tag:Name,Values=${INSTANCE_NAME}" "Name=instance-state-name,Values=running,pending" \
  --query "Reservations[0].Instances[0].InstanceId" --output text 2>/dev/null || true)

if [ "${INSTANCE_ID}" = "None" ] || [ -z "${INSTANCE_ID}" ]; then
  echo "🚀 Launching EC2 Instance '${INSTANCE_NAME}' (${INSTANCE_TYPE}, 8GB gp3)..."
  INSTANCE_ID=$(aws ec2 run-instances \
    --image-id "${UBUNTU_AMI}" \
    --count 1 \
    --instance-type "${INSTANCE_TYPE}" \
    --key-name "${KEY_NAME}" \
    --security-group-ids "${SG_ID}" \
    --subnet-id "${SUBNET_ID}" \
    --associate-public-ip-address \
    --block-device-mappings '[{"DeviceName":"/dev/sda1","Ebs":{"VolumeSize":8,"VolumeType":"gp3","DeleteOnTermination":true}}]' \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${INSTANCE_NAME}}]" \
    --region "${REGION}" \
    --query "Instances[0].InstanceId" --output text)
  echo "   Created instance: ${INSTANCE_ID}"
  echo "   Waiting for instance to be in 'running' state..."
  aws ec2 wait instance-running --instance-ids "${INSTANCE_ID}" --region "${REGION}"
fi

# 8. Retrieve Public IP
PUBLIC_IP=$(aws ec2 describe-instances --instance-ids "${INSTANCE_ID}" --region "${REGION}" --query "Reservations[0].Instances[0].PublicIpAddress" --output text)
echo "✅ EC2 is Running! Public IP: ${PUBLIC_IP}"

# 9. Wait for SSH to be responsive
echo "⏳ Waiting for SSH daemon to respond..."
while ! nc -z -w 3 "${PUBLIC_IP}" 22 2>/dev/null; do
  echo "   Waiting for port 22..."
  sleep 5
done

# Wait for cloud-init / apt locks to clear
echo "⏳ Initializing remote host packages (Docker, Compose, AWS CLI)..."
ssh -i "${PEM_PATH}" -o StrictHostKeyChecking=no -o ConnectTimeout=10 "ubuntu@${PUBLIC_IP}" << 'REMOTE_INIT'
sudo apt-get update -y
sudo apt-get install -y docker.io docker-compose-v2 unzip curl net-tools
sudo usermod -aG docker ubuntu

if ! command -v aws &> /dev/null; then
  curl -s "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
  unzip -q awscliv2.zip
  sudo ./aws/install
  rm -rf aws awscliv2.zip
fi
mkdir -p ~/app
REMOTE_INIT

# 10. Configure AWS Credentials on EC2 for ECR pull
echo "🔐 Syncing AWS credentials to EC2 for ECR authentication..."
AWS_KEY=$(aws configure get aws_access_key_id)
AWS_SECRET=$(aws configure get aws_secret_access_key)
ssh -i "${PEM_PATH}" -o StrictHostKeyChecking=no "ubuntu@${PUBLIC_IP}" << REMOTE_AWS
mkdir -p ~/.aws
cat << EOF > ~/.aws/config
[default]
region = ${REGION}
output = json
EOF

cat << EOF > ~/.aws/credentials
[default]
aws_access_key_id = ${AWS_KEY}
aws_secret_access_key = ${AWS_SECRET}
EOF
chmod 600 ~/.aws/*
REMOTE_AWS

# 11. Copy App Config & Deploy Stack
echo "📂 Uploading docker-compose & environment files to EC2..."
scp -i "${PEM_PATH}" -o StrictHostKeyChecking=no "${ROOT_DIR}/aws-deploy/docker-compose.prod.yml" "ubuntu@${PUBLIC_IP}:~/app/docker-compose.prod.yml"
scp -i "${PEM_PATH}" -o StrictHostKeyChecking=no "${ROOT_DIR}/aws-deploy/prod.env" "ubuntu@${PUBLIC_IP}:~/app/.env"


echo "🐳 Pulling images and starting TaskManager containers..."
ssh -i "${PEM_PATH}" -o StrictHostKeyChecking=no "ubuntu@${PUBLIC_IP}" << REMOTE_DOCKER
cd ~/app
aws ecr get-login-password --region ${REGION} | sudo docker login --username AWS --password-stdin ${ECR_REGISTRY}
sudo docker compose -f docker-compose.prod.yml pull
sudo docker compose -f docker-compose.prod.yml up -d

echo "⏳ Waiting for Postgres container to become healthy..."
until [ "\$(sudo docker inspect -f '{{.State.Health.Status}}' taskmanager-postgres 2>/dev/null)" = "healthy" ]; do
  sleep 2
done

echo "⚙️ Running DB Migrations..."
sudo docker compose -f docker-compose.prod.yml exec -T backend npm run migrate < /dev/null


echo "⚙️ Running DB Seeds..."
sudo docker compose -f docker-compose.prod.yml exec -T backend npm run seed < /dev/null
sudo docker image prune -f
REMOTE_DOCKER

echo "=========================================================="
echo "🎉 DEPLOYMENT COMPLETE!"
echo "=========================================================="
echo "Frontend URL: http://${PUBLIC_IP}"
echo "Backend API:  http://${PUBLIC_IP}:5000/api"
echo "Healthcheck:  http://${PUBLIC_IP}:5000/api/health"
echo "SSH Access:   ssh -i ${PEM_PATH} ubuntu@${PUBLIC_IP}"
echo "=========================================================="
