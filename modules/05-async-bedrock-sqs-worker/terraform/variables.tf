variable "region" {
  description = "AWS region (must support Bedrock for your chosen model)"
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Project/name prefix for tags and resource names"
  type        = string
  default     = "aws-adventure"
}

variable "bedrock_model_id" {
  description = "Bedrock model ID to invoke"
  type        = string
  default     = "anthropic.claude-3-haiku-20240307"
}

variable "queue_visibility_timeout" {
  description = "SQS visibility timeout (seconds); should exceed Lambda timeout"
  type        = number
  default     = 120
}

variable "lambda_timeout_seconds" {
  description = "Lambda timeout (seconds); keep under SQS visibility"
  type        = number
  default     = 60
}

variable "lambda_memory_mb" {
  description = "Lambda memory size (MB)"
  type        = number
  default     = 1024
}

variable "output_bucket_force_destroy" {
  description = "Allow Terraform to delete non-empty output bucket on destroy (use carefully)"
  type        = bool
  default     = false
}
