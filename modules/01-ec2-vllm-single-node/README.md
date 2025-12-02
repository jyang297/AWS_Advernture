EC2 vLLM Single Node (Module 01)
================================

Goal
----
Launch a single GPU EC2 instance running vLLM with the OpenAI-compatible API. You will reuse the VPC and instance profile from Module 00.

Guide
-----
1. Fill in Terraform variables for your VPC, subnet, and instance profile from Module 00. You can override via `terraform.tfvars` or CLI flags.
2. Review `terraform/main.tf`:
   - Finds a recent Deep Learning AMI GPU (PyTorch) owned by AWS.
   - Stands up a security group with SSH (optional) and port 8000 for the vLLM API.
   - Creates a single GPU instance (default `g5.2xlarge`) with user data to bootstrap Python + vLLM.
3. Apply:
   ```bash
   cd modules/01-ec2-vllm-single-node/terraform
   terraform init
   terraform plan -out plan.out
   terraform apply plan.out
   ```
4. Use Session Manager (preferred) or SSH to connect. Inspect `/var/log/cloud-init-output.log` to confirm the bootstrap completed.
5. Start the vLLM server with `code/start_vllm_server.sh` on the instance, then call it using `code/client_openai.py`.

Challenge
---------
- Swap the model to a smaller one (e.g., `google/gemma-2b-it`) and lower the `gpu_memory_utilization` in `start_vllm_server.sh` to fit into your GPU.
- Add an EBS volume for model cache (e.g., 200 GiB gp3) and mount it to `/var/lib/vllm`.
- Replace SSH with Session Manager: remove port 22 from the security group and confirm you can still run the server.

Solution Hints
--------------
- Use `aws_volume_attachment` to mount the new EBS volume; format with `mkfs.xfs` in user data or a one-time script.
- For Session Manager, ensure the instance profile from Module 00 remains attached; remove the SSH ingress rule and re-apply.
- vLLM server flags to adjust sizing: `--gpu-memory-utilization`, `--max-num-batched-tokens`, and `--max-num-seqs`.
