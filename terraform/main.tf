terraform {

  /* 
    Updated to use Terraform 1.14 as it is the latest stable version. 
    
    1.14.5 (released 11 February 2026)

    Older version 1.0.x ended security updates in November 2021, 
    so it's important to use a more recent version to ensure we have the latest features and security patches. 
  
  */
  required_version = "~> 1.14.0"

  /*
    Updated AWS provider to version 6.32 (latest stable as of Feb 2026).

    Previously the repository pinned `hashicorp/aws` at "~> 4.0". I upgraded the provider
    to the 6.x series to pick up security fixes and newer resource support.
  */
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.32"
    }
  }

}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "ml-classifier"
      ManagedBy = "terraform"
    }
  }
}

# Data sources for existing infrastructure
data "aws_vpc" "main" {
  tags = {
    Name = "main-vpc"
  }
}

data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }

  tags = {
    Tier = "private"
  }
}

data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }

  tags = {
    Tier = "public"
  }
}

# Security group for the Load Balancer which is public-facing
resource "aws_security_group" "alb" {
  name        = "ml-classifier-alb-sg"
  description = "Security group to allow public HTTP access to the ALB"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"] # Allow HTTP from anywhere
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"] # Allow all outbound traffic
  }
}

#Security Group for the ECS App (Private)
resource "aws_security_group" "app" {
  name        = "ml-classifier-app-sg"
  description = "Security group to allow only traffic from the ALB to the ECS tasks"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    # Only allow traffic if it comes from the ALB's Security Group
    security_groups = [aws_security_group.alb.id] 
  }

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS to AWS services (S3, ECR, CloudWatch, etc)"
    # 443 Required for the AWS APIs (S3 for images, ECR for the image, CloudWatch for logs
  }

  egress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.database.id]
    description     = "PostgreSQL to RDS database"
    #Traffic to RDS Database via port 5432
  }

  tags = {
    Name = "ml-classifier-app"
  }
}

# Application Load Balancer
resource "aws_lb" "main" {
  name               = "ml-classifier-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = data.aws_subnets.public.ids

  tags = {
    Name = "ml-classifier-alb"
  }
}

resource "aws_lb_target_group" "app" {
  name        = "ml-classifier-tg"
  port        = 8080
  protocol    = "HTTP"
  vpc_id      = data.aws_vpc.main.id
  target_type = "ip"

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

# IAM role for ECS tasks
resource "aws_iam_role" "ecs_task_execution" {
  name = "ml-classifier-ecs-execution"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role" "ecs_task" {
  name = "ml-classifier-ecs-task"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "ecs_task" {
  name = "ml-classifier-task-policy"
  role = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:*"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "rds:*"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = "*"
      }
    ]
  })
}
