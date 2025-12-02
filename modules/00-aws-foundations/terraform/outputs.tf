output "vpc_id" {
  description = "VPC ID for reuse in later modules"
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "Public subnet ID for quick tests"
  value       = aws_subnet.public.id
}

output "admin_security_group_id" {
  description = "Security group for admin/testing ingress"
  value       = aws_security_group.admin.id
}

output "instance_profile_name" {
  description = "EC2 instance profile with SSM access"
  value       = aws_iam_instance_profile.ssm_profile.name
}

output "caller_identity" {
  description = "Useful metadata to verify the right AWS account is targeted"
  value = {
    account_id = data.aws_caller_identity.current.account_id
    arn        = data.aws_caller_identity.current.arn
  }
}
