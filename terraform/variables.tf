variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "ml-classifier"
}

variable "ecr_repository_url" {
  description = "ECR repository URL for the container image"
  type        = string
}

variable "image_tag" {
  description = "Container image tag to deploy"
  type        = string
  default     = "latest"
}

variable "acm_certificate_arn" {
  description = "ACM certificate ARN used by the ALB HTTPS listener"
  type        = string
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "mlclassifier"
}

variable "db_username" {
  description = "Database username"
  type        = string
  default     = "admin"
}

variable "db_password" {
  description = "Database password"
  type        = string
  default = "changeme123!"
  sensitive = true
}

variable "ecs_task_cpu" {
  description = "CPU units for the ECS task"
  type        = string
  default     = "2048"
}

variable "ecs_task_memory" {
  description = "Memory for the ECS task"
  type        = string
  default     = "4096"
}

variable "ecs_autoscaling_min_capacity" {
  description = "Minimum number of ECS tasks for Application Auto Scaling"
  type        = number
  default     = 2
}

variable "ecs_autoscaling_max_capacity" {
  description = "Maximum number of ECS tasks for Application Auto Scaling"
  type        = number
  default     = 6
}

variable "ecs_autoscaling_cpu_target" {
  description = "Target average CPU utilization percentage for ECS autoscaling"
  type        = number
  default     = 60
}

variable "ecs_autoscaling_memory_target" {
  description = "Target average memory utilization percentage for ECS autoscaling"
  type        = number
  default     = 75
}

variable "ecs_autoscaling_scale_in_cooldown" {
  description = "Cooldown period in seconds after scale in"
  type        = number
  default     = 180
}

variable "ecs_autoscaling_scale_out_cooldown" {
  description = "Cooldown period in seconds after scale out"
  type        = number
  default     = 60
}

variable "db_instance_class" {
  description = "RDS instance type"
  type        = string
  default     = "db.t3.medium"
}

variable "db_allocated_storage" {
  description = "Initial allocated storage for RDS (GB)"
  type        = number
  default     = 100
}

variable "multi_az" {
  description = "Whether to enable Multi-AZ for RDS"
  type        = bool
  default     = false
}

variable "s3_force_destroy" {
  description = "Allow bucket deletion even if it contains objects. Set to false for production."
  type        = bool
  default     = false 
}
