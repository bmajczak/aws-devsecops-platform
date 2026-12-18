resource "aws_db_subnet_group" "rds-subnet" {
  name       = "rds-subnet"
  subnet_ids = [aws_subnet.main["subnet3"].id, aws_subnet.main["subnet4"].id]

  tags = {
    Name = "RDS Subnet Group"
  }
}

resource "aws_db_instance" "default" {
  allocated_storage       = 20
  backup_retention_period = 7
  db_subnet_group_name    = aws_db_subnet_group.rds-subnet.name
  engine                  = "postgres"
  engine_version          = "18.3"
  instance_class          = "db.t3.micro"
  multi_az                = false
  password                = local.db_creds.password
  username                = local.db_creds.username
  storage_type            = "gp2"
  skip_final_snapshot     = true
  db_name                 = "webapp"
  vpc_security_group_ids = [ aws_security_group.rds_sg.id ]
}