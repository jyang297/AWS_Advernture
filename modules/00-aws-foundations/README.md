AWS Foundations (Module 00)
===========================

Goal
----
Set up a clean AWS starting point: confirm your CLI identity, establish a minimal VPC, and prepare an EC2 instance profile you will reuse in later GPU/vLLM modules.

Guide
-----
1. Run `./code/cli_health_check.sh` to confirm your AWS CLI is authenticated and targeting the right account/region. If it fails, reconfigure the CLI with an IAM user or role credentials per the latest AWS CLI v2 docs.
2. Inspect `terraform/main.tf` to see the baseline VPC, public subnet, internet gateway, and a security group with minimal ports. Note the SSM-friendly instance profile (`AmazonSSMManagedInstanceCore`) so you can avoid SSH.
3. Review `variables.tf` for override points: region, project prefix, and allowed CIDR. Narrow the SSH CIDR to your IP before applying.
4. Apply the stack:
   ```bash
   cd modules/00-aws-foundations/terraform
   terraform init
   terraform plan -out plan.out
   terraform apply plan.out
   ```
5. Capture outputs (VPC ID, subnet IDs, instance profile). You will pass these into later modules to avoid re-creating networking.

Challenge
---------
- Add a private subnet and a NAT gateway for egress from private instances. Update route tables accordingly.
- Create a VPC endpoint for SSM so you can manage instances privately. Update security groups to block SSH entirely and rely on Session Manager.
- Add an AWS Budget that alarms at a low threshold for this project. Keep the threshold small to avoid surprises.

Solution Hints
--------------
- NAT gateway: add an Elastic IP, a NAT gateway in the public subnet, and a route table + association for the private subnet.
- SSM endpoint: create `aws_vpc_endpoint` with service `com.amazonaws.${var.region}.ssm` and `ec2messages/ssmmessages` depending on your client. Attach security groups that allow 443 from your instances.
- Budget: use `aws_budgets_budget` with `time_unit = "MONTHLY"` and a notification for `ACTUAL` spending.
