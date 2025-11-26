# AWS Deployment Guide for vProfile Application

Complete guide for deploying the vProfile application to AWS using the EC2 user data script.

---

## 📋 Prerequisites

Before using the EC2 user data script, you must:

### 1. **Upload Artifacts to S3**

Create an S3 bucket and upload your application files:

```bash
# Create S3 bucket
aws s3 mb s3://vprofile-artifacts-YOUR-ACCOUNT-ID

# Upload WAR file
aws s3 cp target/vprofile-v2.war s3://vprofile-artifacts-YOUR-ACCOUNT-ID/

# Upload database backup
aws s3 cp db_backup.sql s3://vprofile-artifacts-YOUR-ACCOUNT-ID/

# Make files accessible (or use IAM role - recommended)
aws s3api put-object-acl --bucket vprofile-artifacts-YOUR-ACCOUNT-ID --key vprofile-v2.war --acl private
```

### 2. **Create IAM Role for EC2**

The EC2 instance needs permissions to:
- Read from S3 (for downloading WAR and SQL files)
- Write to CloudWatch Logs (for monitoring)

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:ListBucket"
      ],
      "Resource": [
        "arn:aws:s3:::vprofile-artifacts-YOUR-ACCOUNT-ID",
        "arn:aws:s3:::vprofile-artifacts-YOUR-ACCOUNT-ID/*"
      ]
    },
    {
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents",
        "logs:DescribeLogStreams"
      ],
      "Resource": "arn:aws:logs:*:*:log-group:/aws/ec2/vprofile-tomcat:*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "cloudwatch:PutMetricData"
      ],
      "Resource": "*"
    }
  ]
}
```

**Create the role:**
```bash
# Create trust policy
cat > ec2-trust-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "ec2.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF

# Create IAM role
aws iam create-role \
    --role-name vprofile-ec2-role \
    --assume-role-policy-document file://ec2-trust-policy.json

# Attach policy
aws iam put-role-policy \
    --role-name vprofile-ec2-role \
    --policy-name vprofile-ec2-permissions \
    --policy-document file://ec2-permissions.json

# Create instance profile
aws iam create-instance-profile --instance-profile-name vprofile-ec2-profile
aws iam add-role-to-instance-profile \
    --instance-profile-name vprofile-ec2-profile \
    --role-name vprofile-ec2-role
```

### 3. **Get AWS Service Endpoints**

After creating RDS, ElastiCache, and Amazon MQ, collect their endpoints:

```bash
# Get RDS endpoint
aws rds describe-db-instances \
    --db-instance-identifier vprofile-db \
    --query 'DBInstances[0].Endpoint.Address' \
    --output text

# Get ElastiCache endpoint
aws elasticache describe-cache-clusters \
    --cache-cluster-id vprofile-cache \
    --show-cache-node-info \
    --query 'CacheClusters[0].ConfigurationEndpoint.Address' \
    --output text

# Get Amazon MQ endpoint
aws mq describe-broker \
    --broker-id YOUR-BROKER-ID \
    --query 'BrokerInstances[0].Endpoints[0]' \
    --output text
```

---

## 🔧 Configuration Steps

### Step 1: Update User Data Script

Edit [`ec2-tomcat-userdata.sh`](file:///home/esraa/Downloads/sourcecodeseniorwr-Master-automation/aws/ec2-tomcat-userdata.sh) and update these variables:

```bash
# RDS Configuration
RDS_ENDPOINT="vprofile-db.c9akl3example.us-east-1.rds.amazonaws.com"  # ← UPDATE
RDS_PORT="3306"
RDS_DATABASE="accounts"
RDS_USERNAME="appuser"
RDS_PASSWORD="App123456!@#"

# ElastiCache Configuration
MEMCACHED_ENDPOINT="vprofile-cache.abc123.cfg.use1.cache.amazonaws.com"  # ← UPDATE
MEMCACHED_PORT="11211"

# Amazon MQ Configuration
RABBITMQ_ENDPOINT="b-1234abcd-5678-efgh.mq.us-east-1.amazonaws.com"  # ← UPDATE
RABBITMQ_PORT="5671"
RABBITMQ_USERNAME="admin"
RABBITMQ_PASSWORD="AdminPass123!@#"

# Application Configuration
APP_WAR_URL="https://vprofile-artifacts-YOUR-ACCOUNT-ID.s3.amazonaws.com/vprofile-v2.war"  # ← UPDATE
DB_BACKUP_URL="https://vprofile-artifacts-YOUR-ACCOUNT-ID.s3.amazonaws.com/db_backup.sql"  # ← UPDATE
```

### Step 2: Launch EC2 Instance

**Via AWS Console:**

1. Go to **EC2 → Launch Instance**
2. Configure:
   ```
   Name:                    vprofile-tomcat-01
   AMI:                     Ubuntu Server 22.04 LTS
   Instance type:           t2.micro (or t3.small for production)
   Key pair:                Select your key pair
   Network:                 vprofile-vpc
   Subnet:                  vprofile-private-subnet-1
   Auto-assign public IP:   Disable (use ALB)
   Security group:          vprofile-tomcat-sg
   IAM instance profile:    vprofile-ec2-profile  ← IMPORTANT!
   ```

3. **Advanced Details → User Data:**
   - Paste the entire contents of `ec2-tomcat-userdata.sh`

4. Click **Launch Instance**

**Via AWS CLI:**

```bash
# Save user data script
USER_DATA=$(base64 -w 0 ec2-tomcat-userdata.sh)

# Launch instance
aws ec2 run-instances \
    --image-id ami-0c7217cdde317cfec \
    --instance-type t2.micro \
    --key-name your-key-pair \
    --subnet-id subnet-xxxxx \
    --security-group-ids sg-xxxxx \
    --iam-instance-profile Name=vprofile-ec2-profile \
    --user-data file://ec2-tomcat-userdata.sh \
    --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=vprofile-tomcat-01}]'
```

---

## 🔍 Monitoring Deployment

### Check User Data Execution

**Option 1: CloudWatch Logs (Recommended)**

```bash
# View user data logs
aws logs tail /aws/ec2/vprofile-tomcat --follow

# View Tomcat logs
aws logs tail /aws/ec2/vprofile-tomcat --log-stream-name-prefix i-xxxxx/catalina.out --follow
```

**Option 2: SSH to Instance**

```bash
# SSH to instance (via bastion host if in private subnet)
ssh -i your-key.pem ubuntu@PRIVATE-IP

# Check user data log
sudo tail -f /var/log/user-data.log

# Check Tomcat logs
sudo tail -f /opt/tomcat/logs/catalina.out

# Check Tomcat status
sudo systemctl status tomcat
```

### Verify Services

```bash
# Check if Tomcat is running
curl http://localhost:8080/

# Test database connection
mysql -h RDS-ENDPOINT -u appuser -p accounts -e "SHOW TABLES;"

# Test Memcached
telnet MEMCACHED-ENDPOINT 11211
# Type: stats
# Then: quit

# Test RabbitMQ (from EC2)
curl -u admin:AdminPass123!@# https://RABBITMQ-ENDPOINT:8162/api/overview
```

---

## 🚨 Troubleshooting

### Issue 1: WAR File Download Fails

**Error in logs:**
```
ERROR: Could not download WAR file from: https://...
```

**Solutions:**
1. Check S3 bucket permissions
2. Verify IAM role is attached to EC2
3. Test URL manually:
   ```bash
   wget https://your-s3-bucket.s3.amazonaws.com/vprofile-v2.war
   ```

### Issue 2: Database Connection Failed

**Error in logs:**
```
ERROR: Could not connect to RDS after 30 attempts
```

**Solutions:**
1. Check RDS security group allows port 3306 from EC2 security group
2. Verify RDS endpoint is correct
3. Check RDS status is "Available"
4. Test from EC2:
   ```bash
   mysql -h RDS-ENDPOINT -u appuser -p
   ```

### Issue 3: Application Not Starting

**Check Tomcat logs:**
```bash
sudo tail -100 /opt/tomcat/logs/catalina.out
```

**Common issues:**
- Missing MySQL connector JAR (script installs it)
- Wrong database credentials
- Memcached/RabbitMQ not accessible
- Out of memory (increase instance size)

### Issue 4: CloudWatch Logs Not Appearing

**Solutions:**
1. Check IAM role has CloudWatch permissions
2. Manually start CloudWatch agent:
   ```bash
   sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
       -a fetch-config \
       -m ec2 \
       -s \
       -c file:/opt/aws/amazon-cloudwatch-agent/etc/config.json
   ```

---

## ✅ Verification Checklist

After deployment, verify:

- [ ] EC2 instance is running
- [ ] User data script completed successfully (check `/var/log/user-data.log`)
- [ ] Tomcat service is active: `systemctl status tomcat`
- [ ] Application responds on port 8080: `curl http://localhost:8080/`
- [ ] Database tables exist: `mysql -h RDS-ENDPOINT -u appuser -p -e "USE accounts; SHOW TABLES;"`
- [ ] CloudWatch logs are being sent
- [ ] ALB health check passes (if configured)

---

## 🔄 Updating the Application

To deploy a new version:

1. **Upload new WAR to S3:**
   ```bash
   aws s3 cp target/vprofile-v2.war s3://vprofile-artifacts-YOUR-ACCOUNT-ID/
   ```

2. **SSH to EC2 and update:**
   ```bash
   # Download new WAR
   wget https://your-s3-bucket.s3.amazonaws.com/vprofile-v2.war -O /tmp/vprofile-v2.war
   
   # Stop Tomcat
   sudo systemctl stop tomcat
   
   # Backup old version
   sudo mv /opt/tomcat/webapps/ROOT.war /opt/tomcat/webapps/ROOT.war.backup
   
   # Deploy new version
   sudo cp /tmp/vprofile-v2.war /opt/tomcat/webapps/ROOT.war
   sudo chown tomcat:tomcat /opt/tomcat/webapps/ROOT.war
   
   # Start Tomcat
   sudo systemctl start tomcat
   
   # Monitor logs
   sudo tail -f /opt/tomcat/logs/catalina.out
   ```

3. **Or create new EC2 instance** with updated user data (recommended for production)

---

## 📊 Cost Optimization

### Stop Instances When Not in Use

```bash
# Stop EC2 (saves compute cost, keeps storage)
aws ec2 stop-instances --instance-ids i-xxxxx

# Stop RDS (saves instance cost, keeps storage)
aws rds stop-db-instance --db-instance-identifier vprofile-db

# Start when needed
aws ec2 start-instances --instance-ids i-xxxxx
aws rds start-db-instance --db-instance-identifier vprofile-db
```

### Use Auto Scaling

For production, use Auto Scaling Group instead of single EC2:
- Automatically replaces failed instances
- Scales based on load
- Uses the same user data script

---

## 🔐 Security Best Practices

1. **Never hardcode passwords** - Use AWS Secrets Manager:
   ```bash
   # Store credentials
   aws secretsmanager create-secret \
       --name vprofile/rds/credentials \
       --secret-string '{"username":"appuser","password":"App123456!@#"}'
   
   # Retrieve in user data script
   RDS_CREDS=$(aws secretsmanager get-secret-value --secret-id vprofile/rds/credentials --query SecretString --output text)
   RDS_USERNAME=$(echo $RDS_CREDS | jq -r .username)
   RDS_PASSWORD=$(echo $RDS_CREDS | jq -r .password)
   ```

2. **Use private subnets** - EC2 should not have public IP

3. **Rotate credentials** regularly

4. **Enable encryption** for all data at rest and in transit

---

## 📚 Additional Resources

- [AWS RDS Setup Guide](file:///home/esraa/Downloads/sourcecodeseniorwr-Master-automation/docs/AWS_RDS_SETUP_GUIDE.md)
- [EC2 User Data Documentation](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/user-data.html)
- [CloudWatch Logs Agent](https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/QuickStartEC2Instance.html)
