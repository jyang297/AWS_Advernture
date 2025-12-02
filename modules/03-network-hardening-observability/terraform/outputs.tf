output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "Public subnet IDs used by ALB"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "Private subnet IDs used by ASG"
  value       = aws_subnet.private[*].id
}

output "alb_dns_name" {
  description = "ALB DNS name"
  value       = aws_lb.vllm.dns_name
}

output "alb_log_bucket" {
  description = "S3 bucket for ALB access logs"
  value       = var.alb_log_bucket_name != "" ? var.alb_log_bucket_name : aws_s3_bucket.alb_logs[0].bucket
}

output "target_group_arn" {
  description = "Target group ARN for custom scaling or WAF integration"
  value       = aws_lb_target_group.vllm.arn
}

output "autoscaling_group_name" {
  description = "Auto Scaling Group name"
  value       = aws_autoscaling_group.vllm.name
}

output "launch_template_id" {
  description = "Launch template ID"
  value       = aws_launch_template.vllm.id
}
