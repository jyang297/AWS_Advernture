variable "region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Project/name prefix for tags and resource names"
  type        = string
  default     = "aws-adventure"
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.10.0.0/16"
}

variable "ssh_cidr" {
  description = "CIDR allowed to SSH; tighten this before applying"
  type        = string
  default     = "0.0.0.0/0"
}
