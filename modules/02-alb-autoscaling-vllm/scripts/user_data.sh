#!/bin/bash
set -euo pipefail

echo "Updating packages..."
yum update -y
yum install -y python3 python3-pip git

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
MODEL_ID="${MODEL_ID:-${model_id}}"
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

systemctl daemon-reload
systemctl enable --now vllm.service
