# vProfile Multi-Tier Web Application on AWS

A production-ready, multi-tier Java web application deployed on AWS cloud infrastructure using Infrastructure as Code (Terraform) and manual provisioning methods.

![Java](https://img.shields.io/badge/Java-ED8B00?style=for-the-badge&logo=openjdk&logoColor=white)
![Spring](https://img.shields.io/badge/Spring-6DB33F?style=for-the-badge&logo=spring&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-232F3E?style=for-the-badge&logo=amazon-aws&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-00000F?style=for-the-badge&logo=mysql&logoColor=white)

---

## 📋 Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Technologies](#technologies)
- [Features](#features)
- [Prerequisites](#prerequisites)
- [Deployment Options](#deployment-options)
- [Testing & Verification](#testing--verification)
- [Cleanup](#cleanup)
- [Troubleshooting](#troubleshooting)
- [Cost Optimization](#cost-optimization)

---

## 🎯 Overview

vProfile is a multi-tier web application demonstrating enterprise-level cloud deployment practices. The application features user authentication, profile management, and integrates with various AWS managed services for scalability and high availability.

**Key Highlights:**
- ✅ **Infrastructure as Code** using Terraform
- ✅ **Free Tier Optimized** for cost-effective learning
- ✅ **Production-Ready** architecture with ALB, RDS, ElastiCache, and Amazon MQ
- ✅ **Automated Deployment** scripts for quick provisioning

---

## 🏗️ Architecture

The application follows a **3-tier architecture** deployed on AWS:

```
Internet → ALB → EC2 (Tomcat) → RDS (MySQL)
                    ↓
            ElastiCache (Memcached)
                    ↓
            Amazon MQ (RabbitMQ)
```

### AWS Services Used:
- **Application Load Balancer (ALB):** Distributes traffic and provides SSL termination
- **EC2 (t3.micro):** Hosts the Tomcat application server
- **RDS MySQL (db.t3.micro):** Managed relational database
- **ElastiCache (cache.t2.micro):** In-memory caching layer
- **Amazon MQ (mq.t3.micro):** Managed message broker (RabbitMQ)
- **S3:** Artifact storage
- **VPC:** Isolated network with public/private subnets
- **Security Groups:** Network-level security

📊 **[View Detailed Architecture Diagram](file://.gemini/antigravity/brain/f16a51cc-70c6-402b-a175-170e92600886/architecture.md)**

---

## 🛠️ Technologies

### Backend
- **Java 11** - Programming language
- **Spring Boot** - Application framework
- **Spring Security** - Authentication & authorization
- **Hibernate/JPA** - ORM framework
- **Maven** - Build automation

### Infrastructure
- **Terraform 1.6+** - Infrastructure as Code
- **AWS CLI** - Cloud resource management
- **Bash** - Automation scripts

### Services
- **Tomcat 9** - Application server
- **MySQL 5.7** - Relational database
- **Memcached** - Caching layer
- **RabbitMQ 3.13** - Message queue

---

## ✨ Features

- 🔐 **User Authentication** with BCrypt password encryption
- 👤 **User Profile Management** with CRUD operations
- 🗄️ **MySQL Database** for persistent storage
- ⚡ **Memcached Integration** for performance optimization
- 📨 **RabbitMQ Messaging** for asynchronous processing
- 🔒 **SSL/TLS Support** for secure communications
- 📊 **Health Checks** via ALB for high availability

---

## 📦 Prerequisites

### Local Environment
- **Java 11 or higher**
- **Maven 3.6+**
- **AWS CLI** configured with credentials
- **Terraform 1.6+** (for IaC deployment)
- **Git** (for version control)

### AWS Account
- An active AWS account
- IAM user with sufficient permissions
- **Budget Alert:** Set up billing alerts to avoid unexpected charges

---

## 🚀 Deployment Options

### Option 1: Terraform (Recommended)

Deploy the entire infrastructure with a single command:

```bash
# Navigate to terraform directory
cd terraform

# Initialize Terraform
~/bin/terraform init

# Review the plan
~/bin/terraform plan

# Apply the configuration
~/bin/terraform apply -auto-approve
```

📖 **[Complete Terraform Deployment Guide](file://.gemini/antigravity/brain/f16a51cc-70c6-402b-a175-170e92600886/terraform_deployment_guide.md)**

### Option 2: Manual AWS CLI

Step-by-step provisioning using AWS CLI:

📖 **[Quick Start Checklist](file://.gemini/antigravity/brain/f16a51cc-70c6-402b-a175-170e92600886/quickstart_checklist.md)**

---

## 🧪 Testing & Verification

1. **Access the Application:**
   ```
   http://<ALB-DNS-NAME>
   ```

2. **Login Credentials:**
   - **Username:** `admin_vp`
   - **Password:** `admin_vp`

3. **Test Features:**
   - User registration
   - Profile creation/update
   - Database connectivity
   - Caching performance

4. **Health Checks:**
   ```bash
   # Check ALB target health
   aws elbv2 describe-target-health --target-group-arn <TG-ARN>
   
   # Check EC2 status
   aws ec2 describe-instance-status --instance-ids <INSTANCE-ID>
   ```

---

## 🧹 Cleanup

### Terraform Cleanup
```bash
cd terraform
~/bin/terraform destroy -auto-approve
```

### Manual Cleanup
```bash
# Run the automated cleanup script
./cleanup_aws.sh
```

**⚠️ Important:** Always destroy resources when not in use to avoid unnecessary charges, especially the Application Load Balancer (~$16/month).

---

## 🔧 Troubleshooting

### Common Issues

| Issue | Solution |
|-------|----------|
| **HTTP 500 Error** | Check database credentials in `application.properties` |
| **504 Gateway Timeout** | Verify Tomcat is running and deployed correctly |
| **ALB Health Check Failed** | Ensure security group allows traffic from ALB to EC2:8080 |
| **Database Connection Failed** | Verify RDS endpoint and security group rules |

📖 **[Complete Debugging Guide](file://.gemini/antigravity/brain/f16a51cc-70c6-402b-a175-170e92600886/debugging_guide.md)**

---

## 💰 Cost Optimization

### Free Tier Resources
- **EC2:** t3.micro (750 hours/month)
- **RDS:** db.t3.micro (750 hours/month)
- **ElastiCache:** cache.t2.micro
- **Amazon MQ:** mq.t3.micro

### Paid Resources (Destroy When Not in Use)
- **Application Load Balancer:** ~$16-20/month
- **Data Transfer:** Varies based on usage

**Estimated Monthly Cost:** $16-25 (with ALB running)

---

## 📚 Documentation

- **[Implementation Plan](file://.gemini/antigravity/brain/f16a51cc-70c6-402b-a175-170e92600886/implementation_plan.md)** - Detailed project plan
- **[Infrastructure Status](file://.gemini/antigravity/brain/f16a51cc-70c6-402b-a175-170e92600886/infrastructure_status.md)** - Current resource status
- **[Security Best Practices](file://.gemini/antigravity/brain/f16a51cc-70c6-402b-a175-170e92600886/security_group_fix.md)** - Security configuration guide

---

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

---

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

---

## 👨‍💻 Author

**DevOps Engineer** | Cloud Infrastructure Specialist

---

## 🙏 Acknowledgments

- **Spring Framework** - For the robust application framework
- **AWS** - For the comprehensive cloud platform
- **HashiCorp Terraform** - For Infrastructure as Code capabilities

---

**⭐ If this project helped you, please consider giving it a star!**