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

variable "subnet_id" {
  description = "Subnet ID for the instance (public or private with egress)"
  type        = string
}

variable "instance_profile_name" {
  description = "Instance profile with SSM/CloudWatch access"
  type        = string
}

variable "allowed_cidr" {
  description = "CIDR allowed to reach the API/SSH"
  type        = string
  default     = "0.0.0.0/0"
}

variable "instance_type" {
  description = "GPU instance type for vLLM"
  type        = string
  default     = "g5.2xlarge"
}

variable "model_id" {
  description = "Model to load with vLLM"
  type        = string
  default     = "meta-llama/Meta-Llama-3-8B-Instruct"
}

variable "ssh_key_name" {
  description = "Optional EC2 key pair for SSH; leave blank to rely on SSM"
  type        = string
  default     = ""
}

variable "ami_id" {
  description = "Override AMI ID if you want to pin a specific DLAMI"
  type        = string
  default     = ""
}
