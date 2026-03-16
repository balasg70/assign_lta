resource "aws_security_group" "alb" {
  name_prefix = "alb-"
  vpc_id      = aws_vpc.main.id
  ingress { from_port = 443, to_port = 443, protocol = "tcp", cidr_blocks = ["0.0.0.0/0"] }
  egress  { from_port = 8080, to_port = 8080, protocol = "tcp", security_groups = [aws_security_group.ecs_app.id] }
}

resource "aws_security_group" "ecs_app" {
  name_prefix = "ecs-app-"
  vpc_id      = aws_vpc.main.id
  ingress { from_port = 8080, to_port = 8080, protocol = "tcp", security_groups = [aws_security_group.alb.id] }
  egress  { from_port = 5432, to_port = 5432, protocol = "tcp", security_groups = [aws_security_group.aurora.id] }
  egress  { from_port = 443, to_port = 443, protocol = "tcp", cidr_blocks = ["0.0.0.0/0"] }
}

resource "aws_security_group" "aurora" {
  name_prefix = "aurora-"
  vpc_id      = aws_vpc.main.id
  ingress { from_port = 5432, to_port = 5432, protocol = "tcp", security_groups = [aws_security_group.ecs_app.id] }
}
