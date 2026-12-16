resource "aws_lb" "main" {
  count              = var.app_enabled ? 1 : 0
  name               = "pipeline-zero-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [aws_subnet.main.id, aws_subnet.secondary.id]

  tags = {
    Name = "pipeline-zero-alb"
  }
}

resource "aws_lb_target_group" "app" {
  name        = "pipeline-zero-tg"
  port        = 8000
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "ip"

  health_check {
    path                = "/health"
    matcher             = "200"
    interval            = 30
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name = "pipeline-zero-tg"
  }
}

resource "aws_lb_listener" "http" {
  count             = var.app_enabled ? 1 : 0
  load_balancer_arn = aws_lb.main[0].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

output "alb_dns_name" {
  value = var.app_enabled ? aws_lb.main[0].dns_name : "app desligado"
}