#!/bin/bash
# AWS Cleanup Script for vProfile Project
# Deletes all resources created during the migration

echo "========================================="
echo "WARNING: This will delete ALL vProfile resources"
echo "========================================="
echo "Resources to be deleted:"
echo "- EC2 Instance: vprofile-tomcat-server"
echo "- Load Balancer: vprofile-alb"
echo "- RDS Database: vprofile-db"
echo "- ElastiCache: vprofile-cache"
echo "- Amazon MQ: vprofile-mq"
echo "- S3 Bucket: vprofile-artifacts-825669105730"
echo "- Security Groups & VPC"
echo "========================================="

# 1. Terminate EC2 Instance
echo "[1/10] Terminating EC2 Instance..."
INSTANCE_ID=$(aws ec2 describe-instances --filters "Name=tag:Name,Values=vprofile-tomcat-server" --query "Reservations[*].Instances[*].InstanceId" --output text)
if [ ! -z "$INSTANCE_ID" ] && [ "$INSTANCE_ID" != "None" ]; then
    aws ec2 terminate-instances --instance-ids $INSTANCE_ID
    echo "Waiting for instance to terminate..."
    aws ec2 wait instance-terminated --instance-ids $INSTANCE_ID
    echo "Instance terminated."
else
    echo "No EC2 instance found."
fi

# 2. Delete Load Balancer
echo "[2/10] Deleting Load Balancer..."
ALB_ARN=$(aws elbv2 describe-load-balancers --names vprofile-alb --query "LoadBalancers[0].LoadBalancerArn" --output text 2>/dev/null)
if [ ! -z "$ALB_ARN" ] && [ "$ALB_ARN" != "None" ]; then
    aws elbv2 delete-load-balancer --load-balancer-arn $ALB_ARN
    echo "Load Balancer deleted. Waiting for deletion..."
    sleep 15
else
    echo "No Load Balancer found."
fi

# 3. Delete Target Group
echo "[3/10] Deleting Target Group..."
TG_ARN=$(aws elbv2 describe-target-groups --names vprofile-alb-tg --query "TargetGroups[0].TargetGroupArn" --output text 2>/dev/null)
if [ ! -z "$TG_ARN" ] && [ "$TG_ARN" != "None" ]; then
    aws elbv2 delete-target-group --target-group-arn $TG_ARN
    echo "Target Group deleted."
else
    echo "No Target Group found."
fi

# 4. Delete RDS Database
echo "[4/10] Deleting RDS Database..."
aws rds delete-db-instance --db-instance-identifier vprofile-db --skip-final-snapshot --delete-automated-backups 2>/dev/null
echo "RDS deletion initiated (this takes time)."

# 5. Delete ElastiCache
echo "[5/10] Deleting ElastiCache..."
# Try serverless first
aws elasticache delete-serverless-cache --serverless-cache-name vprofile-cache 2>/dev/null
# Try cluster if serverless fails
aws elasticache delete-cache-cluster --cache-cluster-id vprofile-cache 2>/dev/null
echo "ElastiCache deletion initiated."

# 6. Delete Amazon MQ
echo "[6/10] Deleting Amazon MQ..."
MQ_ID=$(aws mq list-brokers --query "BrokerSummaries[?BrokerName=='vprofile-mq'].BrokerId" --output text)
if [ ! -z "$MQ_ID" ] && [ "$MQ_ID" != "None" ]; then
    aws mq delete-broker --broker-id $MQ_ID
    echo "Amazon MQ deletion initiated."
else
    echo "No Amazon MQ broker found."
fi

# 7. Delete S3 Bucket
echo "[7/10] Deleting S3 Bucket..."
aws s3 rb s3://vprofile-artifacts-825669105730 --force 2>/dev/null
echo "S3 bucket deleted."

# 8. Delete IAM Role & Profile
echo "[8/10] Deleting IAM Role..."
aws iam remove-role-from-instance-profile --instance-profile-name vprofile-s3-role --role-name vprofile-s3-role 2>/dev/null
aws iam delete-instance-profile --instance-profile-name vprofile-s3-role 2>/dev/null
aws iam detach-role-policy --role-name vprofile-s3-role --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess 2>/dev/null
aws iam delete-role --role-name vprofile-s3-role 2>/dev/null
echo "IAM role deleted."

# 9. Delete Security Groups
echo "[9/10] Deleting Security Groups..."
# Need to wait for dependencies to clear
echo "Waiting 60 seconds for network interfaces to release..."
sleep 60

aws ec2 delete-security-group --group-name vprofile-alb-sg 2>/dev/null
aws ec2 delete-security-group --group-name vprofile-app-sg 2>/dev/null
aws ec2 delete-security-group --group-name vprofile-backend-sg 2>/dev/null
echo "Security groups deleted."

# 10. Delete VPC (Optional - usually complex due to dependencies)
echo "[10/10] Attempting to delete VPC..."
VPC_ID=$(aws ec2 describe-vpcs --filters "Name=tag:Name,Values=vprofile-vpc" --query "Vpcs[0].VpcId" --output text)
if [ ! -z "$VPC_ID" ] && [ "$VPC_ID" != "None" ]; then
    # Delete Subnets
    SUBNETS=$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID" --query "Subnets[*].SubnetId" --output text)
    for subnet in $SUBNETS; do
        aws ec2 delete-subnet --subnet-id $subnet 2>/dev/null
    done
    
    # Delete IGW
    IGW_ID=$(aws ec2 describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$VPC_ID" --query "InternetGateways[0].InternetGatewayId" --output text)
    if [ ! -z "$IGW_ID" ] && [ "$IGW_ID" != "None" ]; then
        aws ec2 detach-internet-gateway --internet-gateway-id $IGW_ID --vpc-id $VPC_ID 2>/dev/null
        aws ec2 delete-internet-gateway --internet-gateway-id $IGW_ID 2>/dev/null
    fi
    
    aws ec2 delete-vpc --vpc-id $VPC_ID 2>/dev/null
    echo "VPC deletion attempted."
else
    echo "No VPC found."
fi

echo "========================================="
echo "Cleanup commands executed."
echo "Note: RDS, ElastiCache, and MQ take time to fully delete."
echo "Check AWS Console to confirm everything is gone."
echo "========================================="
