#!/usr/bin/env bash
set -euo pipefail

# Start the vLLM OpenAI-compatible server on a bootstrapped EC2 instance.
# Run this after connecting via SSM or SSH. Adjust MODEL_ID or flags as needed.

MODEL_ID="${MODEL_ID:-meta-llama/Meta-Llama-3-8B-Instruct}"
PORT="${PORT:-8000}"

if ! command -v python &>/dev/null; then
  echo "python not found; ensure user data finished or install Python 3." >&2
  exit 1
fi

if [ -f "$HOME/.venv/bin/activate" ]; then
  source "$HOME/.venv/bin/activate"
fi

LOG_DIR="${LOG_DIR:-$HOME/vllm_logs}"
mkdir -p "$LOG_DIR"

echo "Starting vLLM for model ${MODEL_ID} on port ${PORT}..."
python -m vllm.entrypoints.openai.api_server \
  --model "$MODEL_ID" \
  --port "$PORT" \
  --host 0.0.0.0 \
  --gpu-memory-utilization "${GPU_MEMORY_UTILIZATION:-0.85}" \
  --max-num-batched-tokens "${MAX_BATCHED_TOKENS:-4096}" \
  --max-num-seqs "${MAX_PARALLEL_SEQS:-8}" \
  --log-file "$LOG_DIR/api.log"
