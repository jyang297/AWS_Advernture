output "documents_bucket" {
  description = "Bucket for documents and answers"
  value       = aws_s3_bucket.documents.bucket
}

output "dynamodb_table" {
  description = "DynamoDB table storing chunks"
  value       = aws_dynamodb_table.chunks.name
}

output "state_machine_arn" {
  description = "Step Functions state machine ARN"
  value       = aws_sfn_state_machine.rag.arn
}

output "ingest_lambda_name" {
  description = "Ingest Lambda function name"
  value       = aws_lambda_function.ingest.function_name
}

output "answer_lambda_name" {
  description = "Answer Lambda function name"
  value       = aws_lambda_function.answer.function_name
}
