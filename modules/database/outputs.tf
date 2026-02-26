output "db_instance_id" {
  description = "RDS instance identifier"
  value       = aws_db_instance.this.id
}

output "db_instance_arn" {
  description = "RDS instance ARN"
  value       = aws_db_instance.this.arn
}

output "db_instance_endpoint" {
  description = "RDS instance endpoint (host:port)"
  value       = aws_db_instance.this.endpoint
}

output "db_instance_address" {
  description = "RDS instance hostname"
  value       = aws_db_instance.this.address
}

output "db_instance_port" {
  description = "RDS instance port"
  value       = aws_db_instance.this.port
}

output "db_name" {
  description = "Database name"
  value       = aws_db_instance.this.db_name
}

output "db_username" {
  description = "Database master username"
  value       = aws_db_instance.this.username
}

output "security_group_id" {
  description = "Security group ID for database"
  value       = aws_security_group.db.id
}

output "db_subnet_group_name" {
  description = "DB subnet group name"
  value       = aws_db_subnet_group.this.name
}

output "secret_arn" {
  description = "ARN of Secrets Manager secret for DB password"
  value       = aws_secretsmanager_secret.db_password.arn
}

output "secret_name" {
  description = "Name of Secrets Manager secret for DB password"
  value       = aws_secretsmanager_secret.db_password.name
}

output "parameter_group_id" {
  description = "Parameter group ID"
  value       = aws_db_parameter_group.postgres.id
}

output "parameter_group_name" {
  description = "Parameter group name"
  value       = aws_db_parameter_group.postgres.name
}
