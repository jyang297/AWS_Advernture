terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.50"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.5"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region = var.region
}

locals {
  name_prefix     = "${var.project}-rag"
  ingest_log_name = "/aws/adventure/bedrock/rag/ingest"
  answer_log_name = "/aws/adventure/bedrock/rag/answer"
  step_log_name   = "/aws/states/${var.project}-rag"
}

data "aws_caller_identity" "current" {}

resource "random_id" "suffix" {
  byte_length = 3
}

resource "aws_s3_bucket" "documents" {
  bucket        = "${replace(locals.name_prefix, "_", "-")}-${random_id.suffix.hex}"
  force_destroy = var.bucket_force_destroy

  tags = {
    Project = var.project
    Purpose = "rag-documents"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "documents" {
  bucket = aws_s3_bucket.documents.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "documents" {
  bucket                  = aws_s3_bucket.documents.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_dynamodb_table" "chunks" {
  name         = "${locals.name_prefix}-chunks"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "doc_id"
  range_key    = "chunk_id"

  attribute {
    name = "doc_id"
    type = "S"
  }

  attribute {
    name = "chunk_id"
    type = "S"
  }

  tags = {
    Project = var.project
    Purpose = "rag-chunks"
  }
}

resource "aws_cloudwatch_log_group" "ingest" {
  name              = locals.ingest_log_name
  retention_in_days = 14

  tags = {
    Project = var.project
  }
}

resource "aws_cloudwatch_log_group" "answer" {
  name              = locals.answer_log_name
  retention_in_days = 14

  tags = {
    Project = var.project
  }
}

resource "aws_cloudwatch_log_group" "stepfn" {
  name              = locals.step_log_name
  retention_in_days = 14

  tags = {
    Project = var.project
  }
}

data "archive_file" "ingest_zip" {
  type        = "zip"
  source_dir  = "${path.module}/../code/ingest"
  output_path = "${path.module}/ingest.zip"
}

data "archive_file" "answer_zip" {
  type        = "zip"
  source_dir  = "${path.module}/../code/answer"
  output_path = "${path.module}/answer.zip"
}

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "ingest" {
  name               = "${locals.name_prefix}-ingest-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json

  tags = {
    Project = var.project
  }
}

resource "aws_iam_role" "answer" {
  name               = "${locals.name_prefix}-answer-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json

  tags = {
    Project = var.project
  }
}

data "aws_iam_policy_document" "ingest" {
  statement {
    sid    = "Logs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = [
      "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:${locals.ingest_log_name}:*"
    ]
  }

  statement {
    sid       = "DynamoWrite"
    effect    = "Allow"
    actions   = ["dynamodb:PutItem", "dynamodb:BatchWriteItem"]
    resources = [aws_dynamodb_table.chunks.arn]
  }

  statement {
    sid       = "S3Read"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.documents.arn}/*"]
  }
}

data "aws_iam_policy_document" "answer" {
  statement {
    sid    = "Logs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = [
      "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:${locals.answer_log_name}:*"
    ]
  }

  statement {
    sid       = "DynamoRead"
    effect    = "Allow"
    actions   = ["dynamodb:Query", "dynamodb:GetItem", "dynamodb:Scan"]
    resources = [aws_dynamodb_table.chunks.arn]
  }

  statement {
    sid     = "WriteOutputs"
    effect  = "Allow"
    actions = ["s3:PutObject", "s3:AbortMultipartUpload", "s3:ListBucket"]
    resources = [
      aws_s3_bucket.documents.arn,
      "${aws_s3_bucket.documents.arn}/*"
    ]
  }

  statement {
    sid       = "InvokeBedrock"
    effect    = "Allow"
    actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "ingest" {
  name   = "${locals.name_prefix}-ingest-inline"
  role   = aws_iam_role.ingest.id
  policy = data.aws_iam_policy_document.ingest.json
}

resource "aws_iam_role_policy" "answer" {
  name   = "${locals.name_prefix}-answer-inline"
  role   = aws_iam_role.answer.id
  policy = data.aws_iam_policy_document.answer.json
}

resource "aws_lambda_function" "ingest" {
  function_name = "${locals.name_prefix}-ingest"
  role          = aws_iam_role.ingest.arn
  filename      = data.archive_file.ingest_zip.output_path
  source_code_hash = data.archive_file.ingest_zip.output_base64sha256
  handler          = "lambda_function.handler"
  runtime          = "python3.12"
  memory_size      = 512
  timeout          = 30
  architectures    = ["arm64"]

  environment {
    variables = {
      TABLE_NAME  = aws_dynamodb_table.chunks.name
      CHUNK_SIZE  = tostring(var.chunk_size)
      LOG_LEVEL   = "INFO"
    }
  }

  tags = {
    Project = var.project
    Service = "rag-ingest"
  }
}

resource "aws_lambda_function" "answer" {
  function_name = "${locals.name_prefix}-answer"
  role          = aws_iam_role.answer.arn
  filename      = data.archive_file.answer_zip.output_path
  source_code_hash = data.archive_file.answer_zip.output_base64sha256
  handler          = "lambda_function.handler"
  runtime          = "python3.12"
  memory_size      = 1024
  timeout          = 60
  architectures    = ["arm64"]

  environment {
    variables = {
      TABLE_NAME    = aws_dynamodb_table.chunks.name
      MODEL_ID      = var.bedrock_model_id
      OUTPUT_BUCKET = aws_s3_bucket.documents.bucket
      OUTPUT_PREFIX = "answers"
      TOP_K         = tostring(var.top_k)
      LOG_LEVEL     = "INFO"
    }
  }

  tags = {
    Project = var.project
    Service = "rag-answer"
  }
}

data "aws_iam_policy_document" "step_assume" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["states.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "stepfn" {
  name               = "${locals.name_prefix}-step-role"
  assume_role_policy = data.aws_iam_policy_document.step_assume.json

  tags = {
    Project = var.project
  }
}

data "aws_iam_policy_document" "stepfn" {
  statement {
    sid       = "InvokeLambdas"
    effect    = "Allow"
    actions   = ["lambda:InvokeFunction"]
    resources = [
      aws_lambda_function.ingest.arn,
      aws_lambda_function.answer.arn
    ]
  }

  statement {
    sid    = "Logs"
    effect = "Allow"
    actions = [
      "logs:CreateLogDelivery",
      "logs:GetLogDelivery",
      "logs:UpdateLogDelivery",
      "logs:DeleteLogDelivery",
      "logs:ListLogDeliveries",
      "logs:PutResourcePolicy",
      "logs:DescribeResourcePolicies",
      "logs:DescribeLogGroups"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "stepfn" {
  name   = "${locals.name_prefix}-step-inline"
  role   = aws_iam_role.stepfn.id
  policy = data.aws_iam_policy_document.stepfn.json
}

data "aws_iam_policy_document" "state_logging" {
  statement {
    sid    = "AllowCWLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["*"]
  }
}

resource "aws_sfn_state_machine" "rag" {
  name     = "${locals.name_prefix}-sm"
  role_arn = aws_iam_role.stepfn.arn

  logging_configuration {
    level = "ALL"
    include_execution_data = true
    destinations = [aws_cloudwatch_log_group.stepfn.arn]
  }

  definition = jsonencode({
    Comment = "RAG pipeline: ingest -> query -> answer"
    StartAt = "Ingest"
    States = {
      Ingest = {
        Type = "Task"
        Resource = aws_lambda_function.ingest.arn
        ResultPath = "$.ingestResult"
        Next = "Answer"
      }
      Answer = {
        Type = "Task"
        Resource = aws_lambda_function.answer.arn
        ResultPath = "$.answerResult"
        End = true
      }
    }
  })
}
