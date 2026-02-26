# ECS Cluster
resource "aws_ecs_cluster" "main" {
  name = "ml-classifier-cluster"

  tags = {
    Name = "ml-classifier-cluster"
  }
}

# CloudWatch Log Group
resource "aws_cloudwatch_log_group" "app" {
  name = "/ecs/ml-classifier"

  tags = {
    Name = "ml-classifier-logs"
  }
}

# ECS Task Definition
resource "aws_ecs_task_definition" "app" {
  family                   = "ml-classifier"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]

/*
  Substantial reduction from 4vCPU/16GB to 2vCPU/4GB.
  This cuts memory costs by 75% while providing a 4GB RAM ceiling, 
  which is more than sufficient for most CPU-based ML model weights and image processing buffers.
*/
  cpu    = "2048"  # 2 vCPU
  memory = "4096" # 4 GB

  execution_role_arn = aws_iam_role.ecs_task_execution.arn
  task_role_arn      = aws_iam_role.ecs_task.arn

  container_definitions = jsonencode([
    {
      name  = "ml-classifier"
      image = "${var.ecr_repository_url}:${var.image_tag}"

      portMappings = [
        {
          containerPort = 8080
          hostPort      = 8080
          protocol      = "tcp"
        }
      ]

      environment = [
        {
          name  = "DB_HOST"
          value = aws_db_proxy.main.endpoint 
        },
        {
          name  = "DB_PORT"
          value = "5432"
        },
        {
          name  = "DB_NAME"
          value = var.db_name
        },
        {
          name  = "DB_USER"
          value = var.db_username
        },
        {
          name  = "S3_BUCKET"
          value = aws_s3_bucket.images.id
        },
        {
          name  = "AWS_REGION"
          value = var.aws_region
        }
      ]

      secrets = [
        {
          name      = "DB_PASSWORD"
          valueFrom = "${aws_secretsmanager_secret.db_password.arn}:password::"
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.app.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }

    }
  ])

  tags = {
    Name = "ml-classifier-task"
  }
}

# ECS Service
resource "aws_ecs_service" "app" {
  name            = "ml-classifier-service"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  launch_type     = "FARGATE"

  desired_count = 3

  deployment_maximum_percent         = 200
  deployment_minimum_healthy_percent = 50

  network_configuration {
    subnets          = data.aws_subnets.private.ids
    security_groups  = [aws_security_group.app.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.app.arn
    container_name   = "ml-classifier"
    container_port   = 8080
  }

  tags = {
    Name = "ml-classifier-service"
  }

}

resource "aws_appautoscaling_target" "ecs_service_desired_count" {
  max_capacity       = var.ecs_autoscaling_max_capacity
  min_capacity       = var.ecs_autoscaling_min_capacity
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.app.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"

  depends_on = [aws_ecs_service.app]
}

resource "aws_appautoscaling_policy" "ecs_cpu_target_tracking" {
  name               = "ml-classifier-ecs-cpu-target-tracking"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs_service_desired_count.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_service_desired_count.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs_service_desired_count.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }

    target_value       = var.ecs_autoscaling_cpu_target
    scale_in_cooldown  = var.ecs_autoscaling_scale_in_cooldown
    scale_out_cooldown = var.ecs_autoscaling_scale_out_cooldown
  }
}

resource "aws_appautoscaling_policy" "ecs_memory_target_tracking" {
  name               = "ml-classifier-ecs-memory-target-tracking"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs_service_desired_count.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_service_desired_count.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs_service_desired_count.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageMemoryUtilization"
    }

    target_value       = var.ecs_autoscaling_memory_target
    scale_in_cooldown  = var.ecs_autoscaling_scale_in_cooldown
    scale_out_cooldown = var.ecs_autoscaling_scale_out_cooldown
  }
}

