Bedrock RAG Orchestration (Module 06)
=====================================

Goal
----
Build a small retrieval-augmented generation (RAG) pipeline with Step Functions orchestrating: document ingest to S3, metadata indexing in DynamoDB, retrieval, and a Bedrock call that cites sources. Everything is Terraform-defined—no console steps.

Guide
-----
1. Prereqs: Bedrock in your region, and allowlisted model. This module uses serverless primitives (Lambda, Step Functions, DynamoDB, S3). Update `terraform/variables.tf` for region, model, and bucket prefix.
2. What Terraform builds:
   - S3 bucket for documents, DynamoDB table for chunks/metadata, and CloudWatch Logs for the state machine.
   - Two Lambdas: `ingest` chunks small text blobs into DynamoDB; `answer` retrieves top-N chunks and calls Bedrock with citations.
   - Step Functions state machine: `PutObject -> Trigger ingestion -> Query -> Invoke Bedrock -> Persist answer`.
   - IAM policies scoped to these resources; no console configuration required.
3. Apply:
   ```bash
   cd modules/06-bedrock-rag-stepfunctions/terraform
   terraform init
   terraform plan -out plan.out
   terraform apply plan.out
   ```
4. Ingest a doc:
   ```bash
   aws s3 cp sample.txt "s3://$(terraform output -raw documents_bucket)/docs/sample.txt"
   aws stepfunctions start-execution \
     --state-machine-arn "$(terraform output -raw state_machine_arn)" \
     --input '{"document_key":"docs/sample.txt","question":"Summarize this file"}'
   ```
5. Check outputs:
   - DynamoDB table for stored chunks.
   - S3 `answers/` prefix for state machine outputs.
   - CloudWatch Logs: `/aws/adventure/bedrock/rag/ingest` and `/aws/adventure/bedrock/rag/answer`, plus Step Functions execution logs.

Challenge
---------
- Add embeddings retrieval: integrate Amazon Bedrock Titan Embeddings or another provider; store vectors in DynamoDB (binary) and use cosine similarity in Lambda (small scale) or swap to OpenSearch Serverless for vector search.
- Add guardrails: reject documents above a size threshold; enforce MIME/type allowlist; add content moderation on retrieved context before the Bedrock call.
- Add concurrency controls: use DynamoDB conditional writes for idempotent ingests and a Step Functions map state for batch Q&A while keeping execution cost bounded.

Solution Hints
--------------
- Titan Embeddings: call `bedrock:InvokeModel` on an embeddings model, store the vector in DynamoDB with a projected attribute, and compute similarity in Lambda (watch item size limits).
- Guardrails: Lambda can short-circuit on content type/size and return a failure state; add a Catch in Step Functions to route to a DLQ SNS topic.
- Concurrency: use `Map` with `maxConcurrency` set; for idempotency, include a checksum attribute and reject duplicates with `ConditionExpression` in DynamoDB `PutItem`.
