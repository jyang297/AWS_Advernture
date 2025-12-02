#!/bin/bash
set -euo pipefail

MODEL_ID="${model_id}"
LOG_GROUP_NAME="${log_group_name}"

echo "Updating packages..."
yum update -y
yum install -y python3 python3-pip git amazon-cloudwatch-agent

useradd --create-home --shell /bin/bash vllm || true

sudo -u vllm -i <<'INNER'
set -euo pipefail
cd ~
python3 -m venv .venv
source .venv/bin/activate
pip install --upgrade pip
pip install "vllm[all]" "transformers>=4.39.0" torch --extra-index-url https://download.pytorch.org/whl/cu121
mkdir -p ~/vllm_logs
cat >~/start_vllm.sh <<'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
source /home/vllm/.venv/bin/activate
MODEL_ID="${MODEL_ID:-'"${MODEL_ID}"'}"
LOG_DIR=/home/vllm/vllm_logs
mkdir -p "$LOG_DIR"
python -m vllm.entrypoints.openai.api_server \
  --model "$MODEL_ID" \
  --port 8000 \
  --host 0.0.0.0 \
  --gpu-memory-utilization "${GPU_MEMORY_UTILIZATION:-0.85}" \
  --max-num-batched-tokens "${MAX_BATCHED_TOKENS:-4096}" \
  --max-num-seqs "${MAX_PARALLEL_SEQS:-8}" \
  --log-file "$LOG_DIR/api.log" \
  --disable-log-requests
SCRIPT
chmod +x ~/start_vllm.sh
INNER

chown vllm:vllm /home/vllm/start_vllm.sh

cat >/etc/systemd/system/vllm.service <<'UNIT'
[Unit]
Description=vLLM OpenAI-compatible API
After=network.target
StartLimitIntervalSec=0

[Service]
Type=simple
User=vllm
Group=vllm
Restart=always
RestartSec=5
ExecStart=/home/vllm/start_vllm.sh
WorkingDirectory=/home/vllm
Environment=HF_HOME=/home/vllm/.cache/huggingface

[Install]
WantedBy=multi-user.target
UNIT

# CloudWatch Agent config to ship vLLM logs and basic metrics
cat >/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<'CWCONFIG'
{
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/home/vllm/vllm_logs/api.log",
            "log_group_name": "'"${LOG_GROUP_NAME}"'",
            "log_stream_name": "{instance_id}-vllm-api",
            "timestamp_format": "%Y-%m-%d %H:%M:%S"
          }
        ]
      }
    }
  },
  "metrics": {
    "append_dimensions": {
      "InstanceId": "${aws:InstanceId}"
    },
    "metrics_collected": {
      "statsd": {
        "service_address": ":8125",
        "metrics_collection_interval": 60
      },
      "cpu": {
        "measurement": ["cpu_usage_idle", "cpu_usage_user", "cpu_usage_system"],
        "metrics_collection_interval": 60,
        "resources": ["*"]
      }
    }
  }
}
CWCONFIG

systemctl daemon-reload
systemctl enable --now vllm.service
systemctl enable --now amazon-cloudwatch-agent
