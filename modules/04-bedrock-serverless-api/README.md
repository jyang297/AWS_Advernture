Bedrock Serverless API (Module 04)
==================================

Goal
----
Expose a minimal Bedrock text generation API using Lambda + HTTP API (API Gateway v2). All IAM, logging, and integration wiring is done through Terraform—no console clicks. This module is intentionally serverless to contrast with the earlier EC2/vLLM path.

Guide
-----
1. Prereqs: Bedrock is only available in select regions. Set `region` in `terraform/variables.tf` to one of the supported regions (e.g., `us-east-1` or `us-west-2`). Confirm your account has access to the chosen model in the AWS docs/console before applying.
2. Review `terraform/main.tf`:
   - Creates a Lambda function packaged from `code/lambda_function.py` with IAM permissions for Bedrock and CloudWatch Logs.
   - Builds an HTTP API with a single `POST /invoke` route wired to Lambda (proxy integration) and access logs.
   - Exposes the invoke URL as an output; CORS is wide open by default so you can test quickly.
   - Optional: JWT authorizer (set `jwt_issuer` and `jwt_audience`) and WAF v2 ACL with managed rules + rate limiting (on by default, tune `waf_rate_limit`).
3. Apply:
   ```bash
   cd modules/04-bedrock-serverless-api/terraform
   terraform init
   terraform plan -out plan.out
   terraform apply plan.out
   ```
4. Call the API (replace `<url>` with the `api_endpoint` output):
   ```bash
   curl -X POST "<url>/invoke" \
     -H "Content-Type: application/json" \
     -d '{"prompt": "Say hello from AWS Adventure", "max_tokens": 128}'
   ```
   The Lambda response returns a JSON envelope with the model output, duration, and model ID actually invoked.
5. Inspect logs:
   - Lambda: `/aws/adventure/bedrock/api`
   - HTTP API access logs: `/aws/apigateway/adventure-bedrock-http`
   Use `aws logs tail --follow <log-group>` from the CLI.

Challenge
---------
- Swap to a streaming handler by using `InvokeModelWithResponseStream` and upgrade the API to WebSocket or chunked responses.
- Restrict access: add JWT authorizers on API Gateway (Cognito or a custom authorizer Lambda) and tighten CORS to trusted origins.
- Externalize model settings: move temperature/top_p/max_tokens to API request fields with validation; add guardrails for prompt length and rate limits (consider WAF for HTTP APIs).
- Add structured metrics: emit `cold_start`, `latency_ms`, and `model_id` to CloudWatch EMF, then create alarms on p95 latency and 5xx.

Solution Hints
--------------
- Streaming requires switching to `bedrock-runtime` streaming APIs and handling event chunks; review the latest Bedrock streaming examples in the AWS docs for your chosen model family.
- JWT authorizers for HTTP API use `aws_apigatewayv2_authorizer`. Attach to the route and set `authorization_type = "JWT"` with issuer/audience from Cognito or your IdP.
- For rate limits/WAF, create an `aws_wafv2_web_acl` with managed rule sets and associate it to the API via `aws_wafv2_web_acl_association`.
