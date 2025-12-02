output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.vllm.id
}

output "public_dns" {
  description = "Public DNS for testing the API"
  value       = aws_instance.vllm.public_dns
}

output "security_group_id" {
  description = "Security group controlling API/SSH access"
  value       = aws_security_group.vllm.id
}

output "ami_id" {
  description = "AMI used for reproducibility"
  value       = aws_instance.vllm.ami
}
