variable "region" {
  description = "AWS Region"
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets"
  type        = list(string)
  default     = ["10.0.3.0/24", "10.0.4.0/24"]
}

variable "availability_zones" {
  description = "Availability Zones"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "db_username" {
  description = "Database master username"
  default     = "appuser"
}

variable "db_password" {
  description = "Database master password"
  default     = "App123456" # In production, use secrets manager or input variable
}

variable "db_name" {
  description = "Database name"
  default     = "accounts"
}

variable "instance_type" {
  description = "EC2 Instance Type"
  default     = "t3.micro"
}

variable "ami_id" {
  description = "AMI ID for EC2 (Ubuntu 22.04 LTS in us-east-1)"
  default     = "ami-0c7217cdde317cfec" 
}

variable "key_name" {
  description = "SSH Key Pair Name"
  default     = "vprofile-key" # Ensure this key exists or create it
}
