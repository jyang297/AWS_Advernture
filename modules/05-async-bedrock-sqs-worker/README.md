Async Bedrock SQS Worker (Module 05)
====================================

Goal
----
Build a decoupled, asynchronous Bedrock inference pipeline using SQS + Lambda + S3. This pattern lets you enqueue prompts and process them in the background, adding resilience and back-pressure compared to a direct API call.

Guide
-----
1. Prereqs: Bedrock must be enabled in your chosen region. Ensure `bedrock:InvokeModel` access for your account. Update `terraform/variables.tf` with your region and preferred model.
2. Review `terraform/main.tf`:
   - Provisions a primary SQS queue with a DLQ, an output S3 bucket, and a Lambda worker built from `code/worker.py`.
   - Attaches IAM allowing the worker to read/delete SQS messages, invoke Bedrock, and write results to S3 + CloudWatch Logs.
   - Configures an event source mapping so Lambda polls the queue automatically.
3. Apply:
   ```bash
   cd modules/05-async-bedrock-sqs-worker/terraform
   terraform init
   terraform plan -out plan.out
   terraform apply plan.out
   ```
4. Enqueue a prompt (replace `<queue-url>` with the output):
   ```bash
   aws sqs send-message --queue-url "<queue-url>" --message-body \
     '{"prompt": "Summarize AWS Lambda in 3 bullets", "metadata": {"source": "cli"}}'
   ```
   Watch the worker logs with `aws logs tail --follow /aws/adventure/bedrock/worker`.
5. Check S3 for results (replace `<bucket>`):
   ```bash
   aws s3 ls "s3://<bucket>/responses/"
   aws s3 cp "s3://<bucket>/responses/<key>" -
   ```

Challenge
---------
- Add payload validation: reject messages without `prompt` and send them to DLQ with a reason code.
- Add CloudWatch Alarms on DLQ depth and Lambda errors; wire alarms to SNS or Slack webhook via Lambda.
- Add a pre/post-processing chain (e.g., PII scrubbing before send, sentiment scoring after receive) using Step Functions or EventBridge Pipes.

Solution Hints
--------------
- Validation can live inside Lambda: on failure, `sqs_client.send_message` to the DLQ with the original payload and a structured error field; then delete the bad message from the main queue.
- Alarms: use `aws_cloudwatch_metric_alarm` on `ApproximateNumberOfMessagesVisible` for the DLQ and on `Errors` metric for Lambda. Notifications can go to SNS with an HTTPS subscription or a chat webhook Lambda target.
- EventBridge Pipes can sit between SQS and Lambda to enrich/transform messages without changing Lambda code. Step Functions is better if you need multi-step, human-in-the-loop approvals.
