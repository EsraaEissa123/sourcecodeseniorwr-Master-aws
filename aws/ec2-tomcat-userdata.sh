#!/bin/bash
################################################################################
# EC2 User Data Script for vProfile Tomcat Application
# This script runs automatically when EC2 instance launches
# 
# Prerequisites:
# - EC2 instance must have IAM role with S3 read access (if using S3 for artifacts)
# - Security group must allow port 8080 from ALB
# - RDS, ElastiCache, and Amazon MQ must be running
#
# Usage: Paste this script in EC2 User Data during instance launch
################################################################################

# Log everything to file and console
exec > >(tee /var/log/user-data.log)
exec 2>&1

set -e  # Exit on any error

echo "======================================"
echo "Starting vProfile Tomcat Setup"
echo "Date: $(date)"
echo "======================================"

################################################################################
# CONFIGURATION VARIABLES - UPDATE THESE!
################################################################################

# RDS Configuration (Get from RDS console after creation)
RDS_ENDPOINT="vprofile-db.c9akl3example.us-east-1.rds.amazonaws.com"
RDS_PORT="3306"
RDS_DATABASE="accounts"
RDS_USERNAME="appuser"
RDS_PASSWORD="App123456!@#"

# ElastiCache Configuration (Get from ElastiCache console)
MEMCACHED_ENDPOINT="vprofile-cache.abc123.cfg.use1.cache.amazonaws.com"
MEMCACHED_PORT="11211"

# Amazon MQ Configuration (Get from Amazon MQ console)
RABBITMQ_ENDPOINT="b-1234abcd-5678-efgh-ijkl-mnopqrstuvwx-1.mq.us-east-1.amazonaws.com"
RABBITMQ_PORT="5671"
RABBITMQ_USERNAME="admin"
RABBITMQ_PASSWORD="AdminPass123!@#"

# Application Configuration
APP_WAR_URL="https://your-s3-bucket.s3.amazonaws.com/vprofile-v2.war"
# Alternative: Use GitHub releases
# APP_WAR_URL="https://github.com/yourusername/yourrepo/releases/download/v1.0/vprofile-v2.war"

# Database Backup URL (for initial import)
DB_BACKUP_URL="https://your-s3-bucket.s3.amazonaws.com/db_backup.sql"

TOMCAT_VERSION="9.0.82"

################################################################################
# SYSTEM SETUP
################################################################################

echo "[1/12] Updating system packages..."
apt update -y
DEBIAN_FRONTEND=noninteractive apt upgrade -y

echo "[2/12] Installing required packages..."
apt install -y \
    openjdk-11-jdk \
    curl \
    wget \
    unzip \
    mysql-client \
    telnet \
    net-tools \
    awscli \
    git

# Verify Java installation
java -version
echo "JAVA_HOME will be: /usr/lib/jvm/java-11-openjdk-amd64"

################################################################################
# TOMCAT INSTALLATION
################################################################################

echo "[3/12] Creating tomcat user..."
useradd -r -m -U -d /opt/tomcat -s /bin/false tomcat || true

echo "[4/12] Downloading Apache Tomcat ${TOMCAT_VERSION}..."
cd /tmp
wget -q https://archive.apache.org/dist/tomcat/tomcat-9/v${TOMCAT_VERSION}/bin/apache-tomcat-${TOMCAT_VERSION}.tar.gz

echo "[5/12] Extracting Tomcat..."
tar xzf apache-tomcat-${TOMCAT_VERSION}.tar.gz -C /opt/tomcat --strip-components=1

# Set correct permissions
chown -R tomcat:tomcat /opt/tomcat
chmod -R u+x /opt/tomcat/bin

################################################################################
# MYSQL CONNECTOR INSTALLATION (CRITICAL!)
################################################################################

echo "[6/12] Installing MySQL Connector for Tomcat..."
cd /tmp
# Download modern MySQL Connector/J 8.0
wget -q https://dev.mysql.com/get/Downloads/Connector-J/mysql-connector-j-8.0.33.tar.gz
tar xzf mysql-connector-j-8.0.33.tar.gz
cp mysql-connector-j-8.0.33/mysql-connector-j-8.0.33.jar /opt/tomcat/lib/
chown tomcat:tomcat /opt/tomcat/lib/mysql-connector-j-8.0.33.jar

echo "✓ MySQL connector installed: /opt/tomcat/lib/mysql-connector-j-8.0.33.jar"

################################################################################
# DATABASE IMPORT
################################################################################

echo "[7/12] Importing database schema to RDS..."

# Wait for RDS to be accessible
echo "Waiting for RDS to be ready..."
MAX_RETRIES=30
RETRY_COUNT=0

while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
    if mysql -h "$RDS_ENDPOINT" -P "$RDS_PORT" -u "$RDS_USERNAME" -p"$RDS_PASSWORD" -e "SELECT 1" > /dev/null 2>&1; then
        echo "✓ RDS connection successful!"
        break
    else
        echo "Waiting for RDS... (attempt $((RETRY_COUNT+1))/$MAX_RETRIES)"
        sleep 10
        RETRY_COUNT=$((RETRY_COUNT+1))
    fi
done

if [ $RETRY_COUNT -eq $MAX_RETRIES ]; then
    echo "ERROR: Could not connect to RDS after $MAX_RETRIES attempts"
    echo "Please check:"
    echo "  - RDS endpoint: $RDS_ENDPOINT"
    echo "  - Security group allows port 3306 from this EC2"
    echo "  - RDS status is 'Available'"
    exit 1
fi

# Download and import database backup
echo "Downloading database backup..."
wget -q -O /tmp/db_backup.sql "$DB_BACKUP_URL" || {
    echo "WARNING: Could not download db_backup.sql from S3"
    echo "Creating database manually..."
    mysql -h "$RDS_ENDPOINT" -P "$RDS_PORT" -u "$RDS_USERNAME" -p"$RDS_PASSWORD" -e "CREATE DATABASE IF NOT EXISTS $RDS_DATABASE;"
}

if [ -f /tmp/db_backup.sql ]; then
    echo "Importing database schema..."
    mysql -h "$RDS_ENDPOINT" -P "$RDS_PORT" -u "$RDS_USERNAME" -p"$RDS_PASSWORD" "$RDS_DATABASE" < /tmp/db_backup.sql
    echo "✓ Database imported successfully!"
    
    # Verify import
    TABLE_COUNT=$(mysql -h "$RDS_ENDPOINT" -P "$RDS_PORT" -u "$RDS_USERNAME" -p"$RDS_PASSWORD" -D "$RDS_DATABASE" -se "SHOW TABLES;" | wc -l)
    echo "✓ Database contains $TABLE_COUNT tables"
fi

################################################################################
# APPLICATION DEPLOYMENT
################################################################################

echo "[8/12] Downloading application WAR file..."
cd /tmp

# Try to download from S3 or GitHub
if wget -q -O vprofile-v2.war "$APP_WAR_URL"; then
    echo "✓ Downloaded WAR from: $APP_WAR_URL"
else
    echo "ERROR: Could not download WAR file from: $APP_WAR_URL"
    echo "Please ensure:"
    echo "  1. WAR file is uploaded to S3 bucket"
    echo "  2. EC2 instance has IAM role with S3 read permissions"
    echo "  3. Or use a public URL (GitHub releases, etc.)"
    exit 1
fi

# Extract WAR to modify application.properties
echo "[9/12] Configuring application properties for AWS..."
mkdir -p /tmp/vprofile-app
cd /tmp/vprofile-app
unzip -q /tmp/vprofile-v2.war

# Update application.properties with AWS endpoints
cat > WEB-INF/classes/application.properties <<EOF
#JDBC Configuration for Database Connection
jdbc.driverClassName=com.mysql.cj.jdbc.Driver
jdbc.url=jdbc:mysql://${RDS_ENDPOINT}:${RDS_PORT}/${RDS_DATABASE}?useUnicode=true&characterEncoding=UTF-8&zeroDateTimeBehavior=convertToNull&serverTimezone=UTC
jdbc.username=${RDS_USERNAME}
jdbc.password=${RDS_PASSWORD}

#Memcached Configuration For Active and StandBy Host
memcached.active.host=${MEMCACHED_ENDPOINT}
memcached.active.port=${MEMCACHED_PORT}
memcached.standBy.host=${MEMCACHED_ENDPOINT}
memcached.standBy.port=${MEMCACHED_PORT}

#RabbitMQ Configuration
rabbitmq.address=${RABBITMQ_ENDPOINT}
rabbitmq.port=${RABBITMQ_PORT}
rabbitmq.username=${RABBITMQ_USERNAME}
rabbitmq.password=${RABBITMQ_PASSWORD}

#Elasticsearch Configuration (Optional - can be disabled)
elasticsearch.host=localhost
elasticsearch.port=9300
elasticsearch.cluster=vprofile
elasticsearch.node=vprofilenode
EOF

echo "✓ Application properties updated with AWS endpoints"

# Repackage WAR with updated configuration
echo "[10/12] Repackaging application..."
jar -cvf /tmp/vprofile-v2-aws.war * > /dev/null 2>&1

# Deploy to Tomcat
echo "Deploying application to Tomcat..."
rm -rf /opt/tomcat/webapps/ROOT
cp /tmp/vprofile-v2-aws.war /opt/tomcat/webapps/ROOT.war
chown tomcat:tomcat /opt/tomcat/webapps/ROOT.war

echo "✓ Application deployed to Tomcat"

################################################################################
# TOMCAT SERVICE CONFIGURATION
################################################################################

echo "[11/12] Configuring Tomcat systemd service..."
cat > /etc/systemd/system/tomcat.service <<'EOF'
[Unit]
Description=Apache Tomcat Web Application Container for vProfile
After=network.target

[Service]
Type=forking

User=tomcat
Group=tomcat

Environment="JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64"
Environment="JAVA_OPTS=-Djava.security.egd=file:///dev/urandom -Djava.awt.headless=true"
Environment="CATALINA_PID=/opt/tomcat/temp/tomcat.pid"
Environment="CATALINA_HOME=/opt/tomcat"
Environment="CATALINA_BASE=/opt/tomcat"
Environment="CATALINA_OPTS=-Xms512M -Xmx1024M -server -XX:+UseParallelGC"

ExecStart=/opt/tomcat/bin/startup.sh
ExecStop=/opt/tomcat/bin/shutdown.sh

RestartSec=10
Restart=always

[Install]
WantedBy=multi-user.target
EOF

# Enable and start Tomcat
systemctl daemon-reload
systemctl enable tomcat
systemctl start tomcat

echo "✓ Tomcat service started"

# Wait for Tomcat to fully start
echo "Waiting for Tomcat to start..."
sleep 15

################################################################################
# CLOUDWATCH LOGS SETUP (OPTIONAL)
################################################################################

echo "[12/12] Setting up CloudWatch Logs..."
cd /tmp
wget -q https://s3.amazonaws.com/amazoncloudwatch-agent/ubuntu/amd64/latest/amazon-cloudwatch-agent.deb
dpkg -i amazon-cloudwatch-agent.deb

# Create CloudWatch config
mkdir -p /opt/aws/amazon-cloudwatch-agent/etc/
cat > /opt/aws/amazon-cloudwatch-agent/etc/config.json <<EOF
{
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/opt/tomcat/logs/catalina.out",
            "log_group_name": "/aws/ec2/vprofile-tomcat",
            "log_stream_name": "{instance_id}/catalina.out",
            "timezone": "UTC"
          },
          {
            "file_path": "/opt/tomcat/logs/localhost_access_log.*.txt",
            "log_group_name": "/aws/ec2/vprofile-tomcat",
            "log_stream_name": "{instance_id}/access.log",
            "timezone": "UTC"
          },
          {
            "file_path": "/var/log/user-data.log",
            "log_group_name": "/aws/ec2/vprofile-tomcat",
            "log_stream_name": "{instance_id}/user-data.log",
            "timezone": "UTC"
          }
        ]
      }
    }
  },
  "metrics": {
    "namespace": "vProfile/Tomcat",
    "metrics_collected": {
      "mem": {
        "measurement": [
          {"name": "mem_used_percent", "rename": "MemoryUsedPercent"}
        ],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": [
          {"name": "used_percent", "rename": "DiskUsedPercent"}
        ],
        "metrics_collection_interval": 60,
        "resources": ["*"]
      }
    }
  }
}
EOF

# Start CloudWatch agent (will fail if IAM role doesn't have permissions - that's OK)
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a fetch-config \
    -m ec2 \
    -s \
    -c file:/opt/aws/amazon-cloudwatch-agent/etc/config.json || echo "CloudWatch agent setup failed (check IAM role)"

################################################################################
# VERIFICATION & HEALTH CHECK
################################################################################

echo ""
echo "======================================"
echo "✓ vProfile Tomcat Setup Complete!"
echo "======================================"

# Display service status
systemctl status tomcat --no-pager -l

echo ""
echo "Configuration Summary:"
echo "----------------------"
echo "Private IP:        $(hostname -I | awk '{print $1}')"
echo "Tomcat Port:       8080"
echo "Application URL:   http://$(hostname -I | awk '{print $1}'):8080/"
echo ""
echo "Backend Services:"
echo "  RDS:             $RDS_ENDPOINT:$RDS_PORT"
echo "  ElastiCache:     $MEMCACHED_ENDPOINT:$MEMCACHED_PORT"
echo "  Amazon MQ:       $RABBITMQ_ENDPOINT:$RABBITMQ_PORT"
echo ""
echo "Logs Location:"
echo "  Tomcat:          /opt/tomcat/logs/catalina.out"
echo "  User Data:       /var/log/user-data.log"
echo "  CloudWatch:      /aws/ec2/vprofile-tomcat (if IAM role configured)"
echo ""

# Test application health
echo "Testing application health..."
sleep 5

if curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/ | grep -q "200\|302"; then
    echo "✓ Application is responding!"
else
    echo "⚠ Application may still be starting... Check logs:"
    echo "  tail -f /opt/tomcat/logs/catalina.out"
fi

echo ""
echo "======================================"
echo "Next Steps:"
echo "1. Configure ALB to point to this instance"
echo "2. Test application via ALB URL"
echo "3. Monitor CloudWatch logs for any errors"
echo "======================================"
