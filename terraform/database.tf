# Database Subnet Group
resource "aws_db_subnet_group" "main" {
  name       = "ml-classifier-db-subnet"
  subnet_ids = data.aws_subnets.private.ids

  tags = {
    Name = "ml-classifier-db-subnet"
  }
}

# Database Security Group
resource "aws_security_group" "database" {
  name        = "ml-classifier-database"
  description = "Security group for ML classifier database"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.main.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "ml-classifier-database"
  }
}

# RDS PostgreSQL Instance
resource "aws_db_instance" "main" {
  identifier = "ml-classifier-db"

  # Upgrade to stay ahead of EOL and avoid Extended Support fees
  engine         = "postgres"
  engine_version = "16.12"

  # t3.medium is sufficient for typical async workload
  # async job with fixed 3-task replica count and low query complexity
  instance_class = "db.t3.medium"

  allocated_storage     = 100
  max_allocated_storage = 500

  # gp2 considered legacy, gp3 offers better performance and 20% cheaper
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]

  multi_az = false

  # No need to expose it publicly, it will be accessed from the app running in the same VPC
  publicly_accessible = false

  # Prevents accidental deletion of the database instance.
  # set deletion_protection = false if you want to delete the database.
  deletion_protection = true

  # Backups for recovery and point-in-time restore
  # Also need backups to enable Blue/Green deployments with RDS
  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  # Creates a snapshot before deleting the database, ensuring data is not lost if the instance is accidentally deleted.
  skip_final_snapshot = false
  final_snapshot_identifier = "ml-classifier-db-final-snapshot"

  # Automation: This tells Terraform to use RDS Blue/Green Deployment
  blue_green_update {
    enabled = true
  }

  # Necessary for major version jumps (13 -> 16)
  allow_major_version_upgrade = true

  # performance insights for monitoring and optimization
  performance_insights_enabled = true
  performance_insights_retention_period = 7

  tags = {
    Name = "ml-classifier-db"
  }
}

