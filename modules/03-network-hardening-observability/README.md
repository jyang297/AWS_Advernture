Network Hardening & Observability (Module 03)
=============================================

Goal
----
Evolve the vLLM deployment to production-leaning patterns: private subnets, NAT for egress, VPC endpoints for control plane traffic, TLS-terminated ALB, stricter security groups, and CloudWatch logging/metrics for the service and ALB.

Guide
-----
1. Variables to set before applying:
   - `certificate_arn`: ACM cert ARN in the same region for your domain (for ALB HTTPS). If you do not have a domain, leave HTTPS as a challenge and keep HTTP temporarily.
   - `instance_profile_name`: reuse from Module 00 (SSM + CW agent).
   - CIDRs: narrow `alb_ingress_cidr` to trusted ranges.
2. What Terraform builds:
   - New VPC with two public + two private subnets, IGW, one NAT gateway (cost-optimized) serving both private subnets, and proper route tables.
   - VPC endpoints for SSM, EC2 messages, ECR (API + DKR), S3 (Gateway), and CloudWatch Logs to keep control/data traffic private.
   - ALB across public subnets; target group on 8000; listener on 443 with your ACM cert (optional 80->443 redirect).
   - Launch template for GPU instances in private subnets, SG allowing only ALB ingress; CloudWatch log group for vLLM logs.
   - ASG with min/des/max, health checks via ALB, and CPU target-tracking scaling.
3. Apply:
   ```bash
   cd modules/03-network-hardening-observability/terraform
   terraform init
   terraform plan -out plan.out
   terraform apply plan.out
   ```
4. After apply, curl the ALB DNS name with HTTPS (or HTTP if you skipped the cert). Use `modules/01-ec2-vllm-single-node/code/client_openai.py --host https://<alb-dns>` to test.
5. Inspect CloudWatch Logs:
   - `/aws/adventure/vllm/api` for vLLM server logs
   - ALB access logs in the S3 bucket output

Challenge
---------
- Enforce TLS only: add an HTTP 80 listener that issues a 301 redirect to HTTPS and remove HTTP altogether after validation.
- Attach AWS WAF to the ALB and enable managed rule groups (e.g., AWSManagedRulesCommonRuleSet). Tune rate limits to your traffic.
- Replace CPU scaling with ALB `RequestCountPerTarget` target tracking or step scaling on `TargetResponseTime`.
- Add lifecycle hooks to drain connections and pre-warm new instances by running a “load model” script before entering service.
- Turn on VPC Flow Logs to CloudWatch Logs for the private subnets and create an alarm on denied traffic spikes.

Solution Hints
--------------
- ALB HTTPS requires the cert in the same region; import or request via ACM in that region. Redirects can be added with a second listener on port 80 using `redirect { protocol = "HTTPS" port = "443" status_code = "HTTP_301" }`.
- WAF: create `aws_wafv2_web_acl` and `aws_wafv2_web_acl_association` with the ALB ARN; start with AWS managed rule sets and a small rate-based rule.
- Pre-warm: add a lifecycle hook on `autoscaling:EC2_INSTANCE_LAUNCHING` and a small lambda/SSM automation to hit the instance’s local API before it registers healthy.
