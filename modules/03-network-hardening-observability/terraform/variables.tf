variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Project/name prefix"
  type        = string
  default     = "aws-adventure"
}

variable "vpc_cidr" {
  description = "VPC CIDR"
  type        = string
  default     = "10.20.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "Two CIDRs for public subnets"
  type        = list(string)
  default     = ["10.20.0.0/24", "10.20.1.0/24"]
}

variable "private_subnet_cidrs" {
  description = "Two CIDRs for private subnets"
  type        = list(string)
  default     = ["10.20.10.0/24", "10.20.11.0/24"]
}

variable "alb_ingress_cidr" {
  description = "CIDR allowed to reach ALB"
  type        = string
  default     = "0.0.0.0/0"
}

variable "instance_profile_name" {
  description = "Instance profile with SSM/CloudWatch permissions"
  type        = string
}

variable "instance_type" {
  description = "GPU instance type for vLLM"
  type        = string
  default     = "g5.2xlarge"
}

variable "desired_capacity" {
  description = "ASG desired capacity"
  type        = number
  default     = 1
}

variable "min_size" {
  description = "ASG min size"
  type        = number
  default     = 1
}

variable "max_size" {
  description = "ASG max size"
  type        = number
  default     = 2
}

variable "model_id" {
  description = "Model to serve with vLLM"
  type        = string
  default     = "meta-llama/Meta-Llama-3-8B-Instruct"
}

variable "certificate_arn" {
  description = "ACM certificate ARN for HTTPS listener (same region as ALB); leave empty to run HTTP only for testing"
  type        = string
  default     = ""
}

variable "ami_id" {
  description = "Override AMI ID if you want to pin a specific DLAMI"
  type        = string
  default     = ""
}

variable "alb_log_bucket_name" {
  description = "Optional pre-created S3 bucket name for ALB access logs; leave blank to let Terraform create one"
  type        = string
  default     = ""
}
