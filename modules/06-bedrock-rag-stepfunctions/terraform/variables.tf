variable "region" {
  description = "AWS region (must support Bedrock)"
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Project/name prefix for tags and resource names"
  type        = string
  default     = "aws-adventure"
}

variable "bedrock_model_id" {
  description = "Bedrock text model for answering questions"
  type        = string
  default     = "anthropic.claude-3-haiku-20240307"
}

variable "bucket_force_destroy" {
  description = "Allow destroy of non-empty buckets (use carefully in dev only)"
  type        = bool
  default     = false
}

variable "chunk_size" {
  description = "Max characters per chunk for DynamoDB items"
  type        = number
  default     = 1200
}

variable "top_k" {
  description = "Number of chunks to retrieve for answering"
  type        = number
  default     = 3
}
