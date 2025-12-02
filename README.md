AWS Adventure: AI, vLLM and More on AWS
==========================

This repo is a guided adventure for learning AWS (cloud practitioner → practitioner/senior) with an AI focus using vLLM and Bedrock. Each module follows a **Guide → Challenge → Solution** flow and uses Terraform for all AWS changes—no console clicking required.

How to use
----------
- Start with `modules/00-aws-foundations`, then move forward. Modules are loosely coupled so you can revisit later stages.
- Read the Guide first, attempt the Challenge on your own, then compare with the Solution hints/patches.
- Keep the AWS docs handy and prefer the latest official references for any command or quota (for example, GPU instance availability, ALB limits, or new managed policies).
- Run Terraform from inside each module directory; use `terraform init`, `terraform plan`, and `terraform apply` when you are ready. Never store real secrets in this repo.
- Default region is `us-east-1`; override with `-var region=...` or environment variables when needed.
 - Every code sample assumes AWS CLI v2+ and current AWS provider (`~>5.50`). If a resource type changed, cross-check the official doc page before applying.

Module map
----------
- `modules/00-aws-foundations`: CLI sanity checks, baseline VPC, instance profile for later GPU work.
- `modules/01-ec2-vllm-single-node`: Single GPU EC2 deployment for vLLM with an OpenAI-compatible API.
- `modules/02-alb-autoscaling-vllm`: Scale-out pattern using an ALB + Auto Scaling Group for vLLM workers.
- `modules/03-network-hardening-observability`: Private subnets + NAT + endpoints, TLS on ALB, CloudWatch logging/metrics, stricter access patterns.
- `modules/04-bedrock-serverless-api`: Serverless Bedrock text generation API via Lambda + HTTP API, with IaC-only IAM and logs.
- `modules/05-async-bedrock-sqs-worker`: Async Bedrock pipeline using SQS + Lambda worker persisting outputs to S3 and emitting structured logs.
- `modules/06-bedrock-rag-stepfunctions`: Retrieval-augmented flow orchestrated by Step Functions with S3 + DynamoDB + Bedrock Lambdas.

What you will practice
----------------------
- AWS core services: IAM roles/profiles, VPC networking, ALB, Auto Scaling, EC2 GPU instances, serverless primitives (Lambda, API Gateway, SQS, S3).
- AI serving: vLLM on EC2 + ALB, Bedrock serverless endpoints, async inference pipelines.
- Terraform habits: input variables, outputs, state hygiene, and incremental evolution between modules.

Safety and costs
----------------
- GPU instances (g5/g6/p4/p5 families) are expensive. Use `terraform destroy` after experiments.
- Prefer AWS Systems Manager Session Manager over SSH. If you do open SSH, restrict CIDRs aggressively.
- Validate quotas in your account/region (some GPU types are opt-in). Check the latest AWS docs if Terraform errors indicate insufficient capacity or permissions.
