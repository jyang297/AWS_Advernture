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
  name_prefix  = "${var.project}-bedrock-worker"
  lambda_log   = "/aws/adventure/bedrock/worker"
  bucket_stage = "responses"
}

data "aws_caller_identity" "current" {}

resource "random_id" "bucket_suffix" {
  byte_length = 3
}

data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/../code"
  output_path = "${path.module}/lambda.zip"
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

resource "aws_iam_role" "lambda" {
  name               = "${locals.name_prefix}-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json

  tags = {
    Project = var.project
  }
}

data "aws_iam_policy_document" "lambda" {
  statement {
    sid    = "Logs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = [
      "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:${local.lambda_log}:*"
    ]
  }

  statement {
    sid       = "SQS"
    effect    = "Allow"
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes", "sqs:ChangeMessageVisibility"]
    resources = [aws_sqs_queue.main.arn, aws_sqs_queue.dlq.arn]
  }

  statement {
    sid       = "BedrockInvoke"
    effect    = "Allow"
    actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = ["*"]
  }

  statement {
    sid     = "WriteOutputs"
    effect  = "Allow"
    actions = ["s3:PutObject", "s3:AbortMultipartUpload", "s3:ListBucket"]
    resources = [
      aws_s3_bucket.outputs.arn,
      "${aws_s3_bucket.outputs.arn}/*"
    ]
  }
}

resource "aws_iam_role_policy" "lambda" {
  name   = "${locals.name_prefix}-inline"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.lambda.json
}

resource "aws_cloudwatch_log_group" "lambda" {
  name              = local.lambda_log
  retention_in_days = 14

  tags = {
    Project = var.project
  }
}

resource "aws_sqs_queue" "dlq" {
  name                      = "${locals.name_prefix}-dlq"
  message_retention_seconds = 1209600

  tags = {
    Project = var.project
    Tier    = "dlq"
  }
}

resource "aws_sqs_queue" "main" {
  name                        = "${locals.name_prefix}-queue"
  visibility_timeout_seconds  = var.queue_visibility_timeout
  message_retention_seconds   = 345600
  receive_wait_time_seconds   = 2
  redrive_policy              = jsonencode({ deadLetterTargetArn = aws_sqs_queue.dlq.arn, maxReceiveCount = 3 })
  sqs_managed_sse_enabled     = true

  tags = {
    Project = var.project
    Tier    = "primary"
  }
}

resource "aws_s3_bucket" "outputs" {
  bucket        = "${replace(locals.name_prefix, "_", "-")}-${random_id.bucket_suffix.hex}"
  force_destroy = var.output_bucket_force_destroy

  tags = {
    Project = var.project
    Purpose = "bedrock-async-outputs"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "outputs" {
  bucket = aws_s3_bucket.outputs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "outputs" {
  bucket                  = aws_s3_bucket.outputs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_lambda_function" "worker" {
  function_name = "${locals.name_prefix}-fn"
  role          = aws_iam_role.lambda.arn
  filename      = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  handler          = "worker.handler"
  runtime          = "python3.12"
  memory_size      = var.lambda_memory_mb
  timeout          = var.lambda_timeout_seconds
  architectures    = ["arm64"]

  environment {
    variables = {
      MODEL_ID       = var.bedrock_model_id
      OUTPUT_BUCKET  = aws_s3_bucket.outputs.bucket
      OUTPUT_PREFIX  = locals.bucket_stage
      LOG_LEVEL      = "INFO"
      DRY_RUN        = "false"
      MAX_TOKENS     = "512"
    }
  }

  tags = {
    Project = var.project
    Service = "bedrock-sqs-worker"
  }
}

resource "aws_lambda_event_source_mapping" "sqs" {
  event_source_arn = aws_sqs_queue.main.arn
  function_name    = aws_lambda_function.worker.arn
  batch_size       = 1
  enabled          = true
}
