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
  name_prefix = "${var.project}-vllm-hardened"
}

data "aws_availability_zones" "available" {
  state = "available"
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

# Networking: VPC, subnets, routes, NAT, endpoints
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name    = "${locals.name_prefix}-vpc"
    Project = var.project
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name    = "${locals.name_prefix}-igw"
    Project = var.project
  }
}

resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name    = "${locals.name_prefix}-public-${count.index}"
    Project = var.project
    Tier    = "public"
  }
}

resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = {
    Name    = "${locals.name_prefix}-private-${count.index}"
    Project = var.project
    Tier    = "private"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name    = "${locals.name_prefix}-public-rt"
    Project = var.project
  }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw.id
}

resource "aws_route_table_association" "public_assoc" {
  count          = 2
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags = {
    Name    = "${locals.name_prefix}-nat-eip"
    Project = var.project
  }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name    = "${locals.name_prefix}-nat"
    Project = var.project
  }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name    = "${locals.name_prefix}-private-rt"
    Project = var.project
  }
}

resource "aws_route_table_association" "private_assoc" {
  count          = 2
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# Gateway VPC endpoint for S3 to avoid NAT egress for S3
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]

  tags = {
    Name    = "${locals.name_prefix}-s3-endpoint"
    Project = var.project
  }
}

resource "aws_security_group" "endpoints" {
  name        = "${locals.name_prefix}-endpoints-sg"
  description = "Interface endpoint access"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTPS from VPC"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${locals.name_prefix}-endpoints-sg"
    Project = var.project
  }
}

locals {
  interface_endpoints = [
    "ssm",
    "ssmmessages",
    "ec2messages",
    "ecr.api",
    "ecr.dkr",
    "logs"
  ]
}

resource "aws_vpc_endpoint" "interface" {
  for_each = toset(local.interface_endpoints)

  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.region}.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.endpoints.id]
  private_dns_enabled = true

  tags = {
    Name    = "${locals.name_prefix}-${each.key}-endpoint"
    Project = var.project
  }
}

# ALB + target group + listener (HTTPS optional)
resource "aws_security_group" "alb" {
  name        = "${locals.name_prefix}-alb-sg"
  description = "ALB ingress"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.alb_ingress_cidr]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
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
  description = "Instances behind ALB"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "vLLM API from ALB only"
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

resource "aws_s3_bucket" "alb_logs" {
  count  = var.alb_log_bucket_name == "" ? 1 : 0
  bucket = var.alb_log_bucket_name == "" ? "${replace(local.name_prefix, "_", "-")}-alb-logs" : var.alb_log_bucket_name

  lifecycle {
    prevent_destroy = false
  }

  tags = {
    Name    = "${locals.name_prefix}-alb-logs"
    Project = var.project
  }
}

resource "aws_s3_bucket_public_access_block" "alb_logs" {
  count                   = var.alb_log_bucket_name == "" ? 1 : 0
  bucket                  = aws_s3_bucket.alb_logs[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "alb_logs" {
  count  = var.alb_log_bucket_name == "" ? 1 : 0
  bucket = aws_s3_bucket.alb_logs[0].id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_lb" "vllm" {
  name               = "${replace(local.name_prefix, "_", "-")}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = aws_subnet.public[*].id

  dynamic "access_logs" {
    for_each = var.alb_log_bucket_name == "" ? [aws_s3_bucket.alb_logs[0].bucket] : [var.alb_log_bucket_name]
    content {
      bucket  = access_logs.value
      enabled = true
    }
  }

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
  vpc_id      = aws_vpc.main.id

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

resource "aws_lb_listener" "https" {
  count             = var.certificate_arn == "" ? 0 : 1
  load_balancer_arn = aws_lb.vllm.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.vllm.arn
  }
}

# Compute: launch template with user data (vLLM + CW agent) and ASG
resource "aws_cloudwatch_log_group" "vllm_api" {
  name              = "/aws/adventure/vllm/api"
  retention_in_days = 14

  tags = {
    Project = var.project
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
    associate_public_ip_address = false
  }

  user_data = base64encode(templatefile("${path.module}/../scripts/user_data.sh", {
    model_id        = var.model_id
    log_group_name  = aws_cloudwatch_log_group.vllm_api.name
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name        = "${locals.name_prefix}"
      Project     = var.project
      DeployedFor = "vllm-hardened"
    }
  }
}

resource "aws_autoscaling_group" "vllm" {
  name                      = "${locals.name_prefix}-asg"
  desired_capacity          = var.desired_capacity
  max_size                  = var.max_size
  min_size                  = var.min_size
  vpc_zone_identifier       = aws_subnet.private[*].id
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
