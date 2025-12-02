#!/usr/bin/env bash
set -euo pipefail

# Quick AWS CLI checks so you know which identity and region Terraform will use.

echo "== AWS CLI identity =="
aws sts get-caller-identity

echo
echo "== Current region (from CLI config or env) =="
aws configure get region || echo "Region not set; set AWS_REGION or configure a profile."

echo
echo "== Simple public AMI lookup to confirm permissions =="
aws ec2 describe-images \
  --owners amazon \
  --filters "Name=name,Values=al2023-ami-*-kernel-6.1-x86_64" \
  --query "Images[0].ImageId" \
  --output text

echo
echo "If any call failed, fix your AWS credentials before moving to Terraform."
