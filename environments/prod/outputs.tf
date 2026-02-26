output "vpc_id" {
  description = "VPC ID"
  value       = data.aws_vpc.main.id
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = data.aws_subnets.private.ids
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = data.aws_subnets.public.ids
}

output "alb_security_group_id" {
  description = "ALB security group ID"
  value       = aws_security_group.alb.id
}

output "app_security_group_id" {
  description = "ECS app security group ID"
  value       = aws_security_group.app.id
}

output "db_instance_endpoint" {
  description = "Database endpoint"
  value       = module.database.db_instance_endpoint
}

output "db_instance_address" {
  description = "Database hostname"
  value       = module.database.db_instance_address
}

output "db_security_group_id" {
  description = "Database security group ID"
  value       = module.database.security_group_id
}

output "db_secret_arn" {
  description = "ARN of the database password secret"
  value       = module.database.secret_arn
}
