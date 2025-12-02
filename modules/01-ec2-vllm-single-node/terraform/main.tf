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
  name_prefix = "${var.project}-vllm-node"
}

data "aws_caller_identity" "current" {}

# Latest AWS Deep Learning AMI GPU (PyTorch) for simplicity; verify against the AWS DLAMI release notes.
data "aws_ami" "dlami_pytorch" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["Deep Learning AMI GPU PyTorch * (Amazon Linux 2)*"]
  }
}

resource "aws_security_group" "vllm" {
  name        = "${locals.name_prefix}-sg"
  description = "Ingress for vLLM API"
  vpc_id      = var.vpc_id

  ingress {
    description = "SSH (tighten or disable)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }

  ingress {
    description = "vLLM OpenAI-compatible API"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${locals.name_prefix}-sg"
    Project = var.project
  }
}

resource "aws_instance" "vllm" {
  ami                         = var.ami_id != "" ? var.ami_id : data.aws_ami.dlami_pytorch.id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [aws_security_group.vllm.id]
  iam_instance_profile        = var.instance_profile_name
  associate_public_ip_address = true
  key_name                    = var.ssh_key_name != "" ? var.ssh_key_name : null

  user_data = <<-EOF
              #!/bin/bash
              set -euo pipefail
              echo "Updating base packages..."
              yum update -y
              echo "Ensuring python3 and git are present..."
              yum install -y python3 python3-pip git
              echo "Creating vllm system user..."
              id vllm || useradd --create-home --shell /bin/bash vllm
              sudo -u vllm -i <<'INNER'
              set -euo pipefail
              cd ~
              python3 -m venv .venv
              source .venv/bin/activate
              pip install --upgrade pip
              pip install "vllm[all]" "transformers>=4.39.0" torch --extra-index-url https://download.pytorch.org/whl/cu121
              mkdir -p ~/vllm_logs
              INNER
              cat >/home/vllm/start_vllm_service.sh <<'SCRIPT'
              #!/usr/bin/env bash
              set -euo pipefail
              source /home/vllm/.venv/bin/activate
              MODEL_ID="${MODEL_ID:-${var.model_id}}"
              LOG_DIR=/home/vllm/vllm_logs
              mkdir -p "$LOG_DIR"
              python -m vllm.entrypoints.openai.api_server \
                --model "$MODEL_ID" \
                --port 8000 \
                --host 0.0.0.0 \
                --gpu-memory-utilization 0.85 \
                --max-num-batched-tokens 4096 \
                --log-file "$LOG_DIR/api.log"
              SCRIPT
              chown vllm:vllm /home/vllm/start_vllm_service.sh
              chmod +x /home/vllm/start_vllm_service.sh
              EOF

  tags = {
    Name        = "${locals.name_prefix}"
    Project     = var.project
    DeployedFor = "vllm-single-node"
  }
}
