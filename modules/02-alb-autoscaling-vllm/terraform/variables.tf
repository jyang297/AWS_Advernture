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

variable "vpc_id" {
  description = "VPC ID from module 00"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for ALB/ASG (use at least two for HA)"
  type        = list(string)
}

variable "alb_ingress_cidr" {
  description = "CIDR allowed to reach the ALB"
  type        = string
  default     = "0.0.0.0/0"
}

variable "instance_profile_name" {
  description = "Instance profile with SSM/CloudWatch permissions"
  type        = string
}

variable "instance_type" {
  description = "GPU instance type"
  type        = string
  default     = "g5.2xlarge"
}

variable "desired_capacity" {
  description = "ASG desired capacity"
  type        = number
  default     = 1
}

variable "min_size" {
  description = "ASG minimum size"
  type        = number
  default     = 1
}

variable "max_size" {
  description = "ASG maximum size"
  type        = number
  default     = 2
}

variable "model_id" {
  description = "Model to serve with vLLM"
  type        = string
  default     = "meta-llama/Meta-Llama-3-8B-Instruct"
}

variable "ami_id" {
  description = "Override AMI ID if you want to pin a specific DLAMI"
  type        = string
  default     = ""
}
