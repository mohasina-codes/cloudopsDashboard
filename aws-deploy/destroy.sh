#!/usr/bin/env bash
# =======================================
# TaskManager Single-Command AWS Teardown Script
# 
# Safely destroys:
#  1. EC2 Instance 'taskmanager-server' & attached EBS volume
#  2. Security Group 'taskmanager-sg'
#  3. Key Pair 'taskManager' (removes AWS registration, keeps local .pem)
# =======================================

set -euo pipefail

REGION="ap-south-1"
INSTANCE_NAME="taskmanager-server"
SG_NAME="taskmanager-sg"
KEY_NAME="taskManager"

echo "============================="
echo "🧹 Starting AWS Teardown for TaskManager"
echo "============================="

# 1. Terminate EC2 Instance
INSTANCE_IDS=$(aws ec2 describe-instances --region "${REGION}" \
  --filters "Name=tag:Name,Values=${INSTANCE_NAME}" "Name=instance-state-name,Values=running,pending,stopped,stopping" \
  --query "Reservations[*].Instances[*].InstanceId" --output text)

if [ -n "${INSTANCE_IDS}" ] && [ "${INSTANCE_IDS}" != "None" ]; then
  echo "🛑 Terminating EC2 instance(s): ${INSTANCE_IDS}..."
  aws ec2 terminate-instances --instance-ids ${INSTANCE_IDS} --region "${REGION}" >/dev/null
  echo "⏳ Waiting for instance termination..."
  aws ec2 wait instance-terminated --instance-ids ${INSTANCE_IDS} --region "${REGION}"
  echo "✅ EC2 instance terminated and EBS volume released."
else
  echo "ℹ️  No active '${INSTANCE_NAME}' EC2 instance found."
fi

# 2. Delete Security Group
echo "🛡️  Checking Security Group '${SG_NAME}'..."
SG_ID=$(aws ec2 describe-security-groups --region "${REGION}" --filters "Name=group-name,Values=${SG_NAME}" --query "SecurityGroups[0].GroupId" --output text 2>/dev/null || echo "None")

if [ "${SG_ID}" != "None" ] && [ -n "${SG_ID}" ]; then
  echo "   Deleting security group ${SG_ID}..."
  # Retry loop in case network interface detachment takes a few seconds
  for i in {1..10}; do
    if aws ec2 delete-security-group --group-id "${SG_ID}" --region "${REGION}" 2>/dev/null; then
      echo "✅ Security group deleted."
      break
    else
      echo "   Waiting for ENI release... (attempt $i/10)"
      sleep 4
    fi
  done
else
  echo "ℹ️  No '${SG_NAME}' security group found."
fi

# 3. Clean Key Pair from AWS
echo "🔑 Cleaning Key Pair '${KEY_NAME}' from AWS..."
KEY_EXISTS=$(aws ec2 describe-key-pairs --region "${REGION}" --key-names "${KEY_NAME}" --query "KeyPairs[0].KeyName" --output text 2>/dev/null || echo "None")
if [ "${KEY_EXISTS}" != "None" ] && [ -n "${KEY_EXISTS}" ]; then
  aws ec2 delete-key-pair --key-name "${KEY_NAME}" --region "${REGION}"
  echo "✅ Key pair '${KEY_NAME}' deleted from AWS."
else
  echo "ℹ️  Key pair '${KEY_NAME}' not registered in AWS."
fi

echo "============================="
echo "🎉 TEARDOWN COMPLETE! ZERO HOURLY COSTS REMAINING."
echo "============================="

