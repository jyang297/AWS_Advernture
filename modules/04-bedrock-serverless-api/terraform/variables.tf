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
  description = "Bedrock model ID to invoke (ensure it is enabled in the selected region)"
  type        = string
  default     = "anthropic.claude-3-haiku-20240307"
}

variable "lambda_memory_mb" {
  description = "Memory size for the Lambda function"
  type        = number
  default     = 1024
}

variable "lambda_timeout_seconds" {
  description = "Timeout for Lambda (keep under the API Gateway limit if fronted by HTTP APIs)"
  type        = number
  default     = 30
}

variable "cors_allowed_origins" {
  description = "CORS allowed origins for HTTP API"
  type        = list(string)
  default     = ["*"]
}

variable "jwt_issuer" {
  description = "JWT issuer URL for HTTP API authorizer (leave empty to disable auth)"
  type        = string
  default     = ""
}

variable "jwt_audience" {
  description = "Allowed JWT audience values"
  type        = list(string)
  default     = []
}

variable "enable_waf" {
  description = "Attach a WAF web ACL with common managed rules"
  type        = bool
  default     = true
}

variable "waf_rate_limit" {
  description = "Rate-based rule limit (requests per 5-minute period per IP)"
  type        = number
  default     = 200
}
