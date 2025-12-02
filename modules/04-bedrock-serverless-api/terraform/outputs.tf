output "api_endpoint" {
  description = "Invoke URL for the HTTP API"
  value       = aws_apigatewayv2_api.http_api.api_endpoint
}

output "lambda_name" {
  description = "Lambda function name"
  value       = aws_lambda_function.bedrock_api.function_name
}

output "bedrock_model_id" {
  description = "Model configured for the Lambda"
  value       = var.bedrock_model_id
}

output "lambda_log_group" {
  description = "CloudWatch log group for Lambda"
  value       = aws_cloudwatch_log_group.lambda.name
}

output "http_api_log_group" {
  description = "CloudWatch log group for HTTP API access logs"
  value       = aws_cloudwatch_log_group.http_api.name
}
