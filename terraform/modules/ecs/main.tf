resource "aws_ecs_cluster" "main" {
  name = "cloud-architect-cluster"
  setting { name = "containerInsights", value = "enabled" }
}

resource "aws_ecs_cluster_capacity_providers" "main" {
  cluster_name       = aws_ecs_cluster.main.name
  capacity_providers = ["FARGATE", "FARGATE_SPOT"]
  default_capacity_provider_strategy {
    base              = 2
    weight            = 1
    capacity_provider = "FARGATE"
  }
  default_capacity_provider_strategy {
    weight            = 3
    capacity_provider = "FARGATE_SPOT"
  }
}

resource "aws_ecs_task_definition" "backend_api" {
  family                   = "backend-api"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 512
  memory                   = 1024
  container_definitions    = jsonencode([
    {
      name      = "backend-api"
      image     = "nginx:latest"
      essential = true
      portMappings = [
        {
          containerPort = 8080
          hostPort      = 8080
          protocol      = "tcp"
        }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = "/ecs/backend-api"
          awslogs-region        = "us-east-1"
          awslogs-stream-prefix = "ecs"
        }
      }
    }
  ])
  # execution_role_arn and task_role_arn from security module
}

resource "aws_ecs_service" "backend_api" {
  name            = "backend-api"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.backend_api.arn
  desired_count   = 2
}

resource "aws_appautoscaling_target" "backend_api" {
  max_capacity       = 20
  min_capacity       = 2
  resource_id        = "service/cloud-architect-cluster/backend-api"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}