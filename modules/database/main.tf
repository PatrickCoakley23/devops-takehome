resource "aws_db_subnet_group" "this" {
	name       = "${var.name}-db-subnet"
	subnet_ids = var.private_subnet_ids

	tags = merge(var.tags, {
		Name = "${var.name}-db-subnet"
	})
}

resource "aws_security_group" "database" {
	name        = "${var.name}-db"
	description = "Security group for database"
	vpc_id      = var.vpc_id

	tags = merge(var.tags, {
		Name = "${var.name}-db"
	})
}

resource "aws_security_group_rule" "db_from_app" {
	type                     = "ingress"
	from_port                = 5432
	to_port                  = 5432
	protocol                 = "tcp"
	security_group_id        = aws_security_group.database.id
	source_security_group_id = var.app_sg_id
	description              = "PostgreSQL access from ECS tasks"
}

resource "aws_secretsmanager_secret" "db_password" {
	name        = "${var.name}-db-password"
	description = "RDS password for ${var.name}"

	tags = var.tags
}

resource "aws_secretsmanager_secret_version" "db_password" {
	secret_id     = aws_secretsmanager_secret.db_password.id
	secret_string = var.db_password
}

resource "aws_db_parameter_group" "postgres" {
	name_prefix = "${var.name}-pg-params"
	family      = var.parameter_group_family

	parameter {
		name  = "log_connections"
		value = "1"
	}

	parameter {
		name  = "log_disconnections"
		value = "1"
	}

	parameter {
		name  = "log_min_duration_statement"
		value = "1000"
	}

	tags = var.tags
}

resource "aws_db_instance" "this" {
	identifier = var.name

	engine         = "postgres"
	engine_version = var.engine_version

	parameter_group_name = aws_db_parameter_group.postgres.name

	instance_class        = var.instance_class
	allocated_storage     = var.allocated_storage
	max_allocated_storage = var.max_allocated_storage
	storage_type          = var.storage_type
	storage_encrypted     = true

	db_name  = var.db_name
	username = var.db_username
	password = var.db_password

	db_subnet_group_name   = aws_db_subnet_group.this.name
	vpc_security_group_ids = [aws_security_group.db.id]

	multi_az            = var.multi_az
	publicly_accessible = false

	deletion_protection     = var.deletion_protection
	backup_retention_period = var.backup_retention_period
	backup_window           = var.backup_window
	maintenance_window      = var.maintenance_window

	skip_final_snapshot       = var.skip_final_snapshot
	final_snapshot_identifier = var.final_snapshot_identifier

	blue_green_update {
		enabled = var.blue_green_update_enabled
	}

	timeouts {
		update = var.update_timeout
	}

	allow_major_version_upgrade = var.allow_major_version_upgrade
	auto_minor_version_upgrade  = var.auto_minor_version_upgrade

	performance_insights_enabled          = var.performance_insights_enabled
	performance_insights_retention_period = var.performance_insights_retention_period

	tags = var.tags
}
