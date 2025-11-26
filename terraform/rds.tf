resource "aws_db_subnet_group" "default" {
  name       = "vprofile-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id

  tags = {
    Name = "vprofile-db-subnet-group"
  }
}

resource "aws_db_instance" "default" {
  allocated_storage      = 20
  storage_type           = "gp2"
  engine                 = "mysql"
  engine_version         = "5.7"
  instance_class         = "db.t3.micro"
  db_name                = var.db_name
  username               = var.db_username
  password               = var.db_password
  parameter_group_name   = "default.mysql5.7"
  skip_final_snapshot    = true
  db_subnet_group_name   = aws_db_subnet_group.default.name
  vpc_security_group_ids = [aws_security_group.backend_sg.id]
  multi_az               = false # Free tier
  publicly_accessible    = false

  tags = {
    Name = "vprofile-db"
  }
}
