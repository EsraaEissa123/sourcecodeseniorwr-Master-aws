resource "aws_mq_broker" "default" {
  broker_name = "vprofile-mq"

  engine_type        = "RabbitMQ"
  engine_version     = "3.13"
  host_instance_type = "mq.t3.micro"
  security_groups    = [aws_security_group.backend_sg.id]
  subnet_ids         = [aws_subnet.private[0].id] # Single instance, single subnet

  user {
    username = "rabbit"
    password = "rabbit_password123" # Update in app properties if needed
  }
  
  logs {
    general = false
  }
  
  deployment_mode = "SINGLE_INSTANCE" # Free tier
  publicly_accessible = false
  auto_minor_version_upgrade = true

  tags = {
    Name = "vprofile-mq"
  }
}
