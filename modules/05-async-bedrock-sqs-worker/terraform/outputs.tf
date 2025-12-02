output "queue_url" {
  description = "Primary SQS queue URL for enqueueing prompts"
  value       = aws_sqs_queue.main.url
}

output "queue_arn" {
  description = "Primary SQS queue ARN"
  value       = aws_sqs_queue.main.arn
}

output "dlq_url" {
  description = "Dead-letter queue URL"
  value       = aws_sqs_queue.dlq.url
}

output "output_bucket" {
  description = "S3 bucket storing inference responses"
  value       = aws_s3_bucket.outputs.bucket
}

output "lambda_name" {
  description = "Worker Lambda function name"
  value       = aws_lambda_function.worker.function_name
}

output "bedrock_model_id" {
  description = "Model used by the worker"
  value       = var.bedrock_model_id
}

output "lambda_log_group" {
  description = "CloudWatch log group for the worker Lambda"
  value       = aws_cloudwatch_log_group.lambda.name
}
