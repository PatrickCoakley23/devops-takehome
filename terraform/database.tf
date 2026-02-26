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

  # Removed egress rule to restrict outbound traffic from the database
  # Typically, databases don't need to initiate outbound connections, and this reduces the attack surface.
  
  tags = {
    Name = "ml-classifier-database"
  }
}

# Separate rule to allow app SG ingress to database (breaks circular dependency)
resource "aws_security_group_rule" "database_from_app" {
  type                     = "ingress"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  security_group_id        = aws_security_group.database.id
  source_security_group_id = aws_security_group.app.id
  description              = "PostgreSQL access from ECS tasks"
}

resource "aws_security_group_rule" "proxy_to_db_internal" {
  type                     = "ingress"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  security_group_id        = aws_security_group.database.id
  source_security_group_id = aws_security_group.database.id
  description              = "Allow RDS Proxy to reach the RDS Instance"
}

# Create the Secret container
resource "aws_secretsmanager_secret" "db_password" {
  name        = "${var.project_name}-db-password"
  description = "RDS password for ml-classifier"
}

# Store the password from tfvars in the Secret
resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id     = aws_secretsmanager_secret.db_password.id
  secret_string = jsonencode({
    # needed by RDS Proxy
    username = var.db_username
    password = var.db_password
    port = 5432
    engine = "postgres"
    host = aws_db_instance.main.address
  }) 
}

resource "aws_iam_role" "rds_proxy_role" {
  name = "ml-classifier-rds-proxy-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "rds.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "rds_proxy_policy" {
  name = "ml-classifier-execution-secrets-policy"
  role = aws_iam_role.rds_proxy_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = [aws_secretsmanager_secret.db_password.arn]
      }
    ]
  })
}

resource "aws_db_proxy" "main" {
  name = "${var.project_name}-proxy"
  engine_family = "POSTGRESQL"
  role_arn = aws_iam_role.rds_proxy_role.arn
  vpc_subnet_ids = data.aws_subnets.private.ids
  vpc_security_group_ids = [aws_security_group.database.id]
  debug_logging  = false
  idle_client_timeout    = 1800
  require_tls            = true

  auth {
    auth_scheme = "SECRETS"
    description = "RDS Proxy Auth"
    iam_auth    = "DISABLED"
    secret_arn  = aws_secretsmanager_secret.db_password.arn # The JSON secret we built
  }
}

resource "aws_db_proxy_default_target_group" "main" {
  db_proxy_name = aws_db_proxy.main.name
}

resource "aws_db_proxy_target" "main" {
  db_instance_identifier = aws_db_instance.main.id
  target_group_name = aws_db_proxy_default_target_group.main.name
  db_proxy_name = aws_db_proxy.main.name
}

resource "aws_db_parameter_group" "postgres16" {
  # name-prefix deals with issue of not being able to modify a parameter group that is already in use.  
  name_prefix   = "ml-classifier-pg16-params"
  family = "postgres16"

  #Provides visibility into connection exhaustion
  parameter {
    name  = "log_connections"
    value = "1"
  }

  parameter {
    name  = "log_disconnections"
    value = "1"
  }

  #  Logs only "Slow Queries" ( > 1 second )
  # Avoids the performance impact of logging "all" statements.
  parameter {
    name  = "log_min_duration_statement"
    value = "1000" 
  }
}

# RDS PostgreSQL Instance
resource "aws_db_instance" "main" {
  identifier = "ml-classifier-db"

  # Upgrade to stay ahead of EOL and avoid Extended Support fees
  engine         = "postgres"
  engine_version = "16.12"

  # Link the new parameter group
  # Prevents a common upgrade failure where a DB tries to start using an old Postgres 13 parameter group on a Postgres 16 engine
  parameter_group_name = aws_db_parameter_group.postgres16.name

  instance_class = var.db_instance_class

  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = 500

  # gp2 considered legacy, gp3 offers better performance and 20% cheaper
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]

  multi_az = var.multi_az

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
  final_snapshot_identifier = "ml-classifier-db-final-snapshot-${formatdate("YYYYMMDD-hhmm", timestamp())}"

  # Automation: This tells Terraform to use RDS Blue/Green Deployment
  blue_green_update {
    enabled = false
  }

  # Large DB migrations can sometimes exceed Terraform's default 20-minute limit
  timeouts {
    update = "2h"
  }

  # Necessary for major version jumps (13 -> 16)
  allow_major_version_upgrade = true
  auto_minor_version_upgrade  = true # Automated security patching

  # performance insights for monitoring and optimization
  performance_insights_enabled = true
  performance_insights_retention_period = 7

  tags = {
    Name = "ml-classifier-db"
  }
}

