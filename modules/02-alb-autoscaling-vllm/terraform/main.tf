terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.50"
    }
  }
}

provider "aws" {
  region = var.region
}

locals {
  name_prefix = "${var.project}-vllm-asg"
}

data "aws_caller_identity" "current" {}

data "aws_ami" "dlami_pytorch" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["Deep Learning AMI GPU PyTorch * (Amazon Linux 2)*"]
  }
}

resource "aws_security_group" "alb" {
  name        = "${locals.name_prefix}-alb-sg"
  description = "ALB ingress"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTP from allowed CIDR"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.alb_ingress_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${locals.name_prefix}-alb-sg"
    Project = var.project
  }
}

resource "aws_security_group" "asg" {
  name        = "${locals.name_prefix}-asg-sg"
  description = "Instances behind the ALB"
  vpc_id      = var.vpc_id

  ingress {
    description     = "vLLM API from ALB"
    from_port       = 8000
    to_port         = 8000
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${locals.name_prefix}-asg-sg"
    Project = var.project
  }
}

resource "aws_lb" "vllm" {
  name               = "${replace(local.name_prefix, "_", "-")}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.subnet_ids

  tags = {
    Name    = "${locals.name_prefix}-alb"
    Project = var.project
  }
}

resource "aws_lb_target_group" "vllm" {
  name        = "${substr(replace(local.name_prefix, "_", "-"), 0, 28)}-tg"
  port        = 8000
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = var.vpc_id

  health_check {
    enabled             = true
    path                = "/health"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 5
    matcher             = "200-399"
  }

  tags = {
    Name    = "${locals.name_prefix}-tg"
    Project = var.project
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.vllm.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.vllm.arn
  }
}

resource "aws_launch_template" "vllm" {
  name_prefix   = "${locals.name_prefix}-lt-"
  image_id      = var.ami_id != "" ? var.ami_id : data.aws_ami.dlami_pytorch.id
  instance_type = var.instance_type

  iam_instance_profile {
    name = var.instance_profile_name
  }

  network_interfaces {
    security_groups             = [aws_security_group.asg.id]
    associate_public_ip_address = true
  }

  user_data = base64encode(templatefile("${path.module}/../scripts/user_data.sh", {
    model_id = var.model_id
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name        = "${locals.name_prefix}"
      Project     = var.project
      DeployedFor = "vllm-asg"
    }
  }
}

resource "aws_autoscaling_group" "vllm" {
  name                      = "${locals.name_prefix}-asg"
  desired_capacity          = var.desired_capacity
  max_size                  = var.max_size
  min_size                  = var.min_size
  vpc_zone_identifier       = var.subnet_ids
  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.vllm.id
    version = "$Latest"
  }

  target_group_arns = [aws_lb_target_group.vllm.arn]

  tag {
    key                 = "Project"
    value               = var.project
    propagate_at_launch = true
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_autoscaling_policy" "cpu_target" {
  name                   = "${locals.name_prefix}-cpu-target"
  autoscaling_group_name = aws_autoscaling_group.vllm.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 50
  }
}
