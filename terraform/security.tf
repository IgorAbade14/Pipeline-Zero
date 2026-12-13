resource "aws_security_group" "alb" {
  name        = "pipeline-zero-alb-sg"
  description = "Security group do ALB"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP da internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Saida liberada"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "pipeline-zero-alb-sg"
  }
}

resource "aws_security_group" "app" {
  name        = "pipeline-zero-app-sg"
  description = "Security group do App"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "API vinda so do ALB"
    from_port       = 8000
    to_port         = 8000
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    description = "Saida liberada"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "pipeline-zero-app-sg"
  }
}