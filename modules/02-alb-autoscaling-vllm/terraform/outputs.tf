output "alb_dns_name" {
  description = "Public DNS of the Application Load Balancer"
  value       = aws_lb.vllm.dns_name
}

output "target_group_arn" {
  description = "Target group ARN for custom scaling policies"
  value       = aws_lb_target_group.vllm.arn
}

output "autoscaling_group_name" {
  description = "Auto Scaling Group name"
  value       = aws_autoscaling_group.vllm.name
}

output "launch_template_id" {
  description = "Launch template ID used by the ASG"
  value       = aws_launch_template.vllm.id
}
