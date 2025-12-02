ALB + Auto Scaling vLLM (Module 02)
===================================

Goal
----
Run multiple vLLM workers behind an Application Load Balancer with an Auto Scaling Group. This shows how to scale GPU inference horizontally while keeping Terraform as the single source of truth.

Guide
-----
1. Prereqs: A VPC with at least two subnets and the SSM-enabled instance profile from Module 00.
2. Review `terraform/main.tf`:
   - Builds an ALB, target group on port 8000, and listener on port 80.
   - Creates a launch template for GPU instances with user data that installs vLLM and runs a systemd service.
   - Configures an Auto Scaling Group with target tracking on average CPU (you can swap to custom metrics later).
3. Update variables in `variables.tf` (VPC ID, subnet IDs, instance profile). Keep `min_size=1` initially to control costs.
4. Apply and wait for the ASG to reach steady state. Check ALB target health from the AWS console or CLI.
5. Curl the ALB DNS name on `/v1/chat/completions` using `code/client_openai.py` by pointing `--host` to `http://<alb-dns>`.

Challenge
---------
- Move the instances to private subnets and add an ALB security group rule to allow inbound only from a trusted CIDR.
- Replace CPU-based scaling with a custom CloudWatch metric for request count or latency (e.g., via `aws_cloudwatch_metric_alarm` on `RequestCountPerTarget`).
- Add a lifecycle hook to drain connections before instance termination.

Solution Hints
--------------
- Private subnets require NAT for package installs; reuse the NAT pattern from Module 00.
- For custom metrics, create a target-tracking policy on `AWS/ApplicationELB` metric `RequestCountPerTarget` with the target group ARN.
- Connection draining: set `deregistration_delay` on the target group and add an Auto Scaling lifecycle hook that publishes to an SNS topic for cleanup notifications.
