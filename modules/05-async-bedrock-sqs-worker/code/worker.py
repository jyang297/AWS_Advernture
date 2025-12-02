"""
Async Bedrock SQS worker.

Expected message body (JSON):
{
  "prompt": "string",
  "max_tokens": 256,          # optional
  "temperature": 0.3,         # optional
  "top_p": 0.9,               # optional
  "metadata": {"source": "..."} # optional
}

The worker calls Bedrock, stores a JSON artifact in S3, and logs a concise status line.
Set DRY_RUN=true to skip Bedrock and return stubbed output (useful for cost control during tests).
"""

import json
import logging
import os
import time
import uuid
from datetime import datetime, timezone
from typing import Any, Dict, Iterable, List

import boto3

LOG_LEVEL = os.environ.get("LOG_LEVEL", "INFO").upper()
MODEL_ID = os.environ.get("MODEL_ID", "anthropic.claude-3-haiku-20240307")
OUTPUT_BUCKET = os.environ["OUTPUT_BUCKET"]
OUTPUT_PREFIX = os.environ.get("OUTPUT_PREFIX", "responses")
DRY_RUN = os.environ.get("DRY_RUN", "false").lower() == "true"
MAX_TOKENS = int(os.environ.get("MAX_TOKENS", "512"))

logger = logging.getLogger()
logger.setLevel(LOG_LEVEL)

bedrock = boto3.client("bedrock-runtime")
s3 = boto3.client("s3")


def _parse_message(body: str) -> Dict[str, Any]:
    payload = json.loads(body)
    if "prompt" not in payload:
        raise ValueError("Missing 'prompt' field in message body")
    return payload


def _build_payload(prompt: str, max_tokens: int, temperature: float, top_p: float) -> Dict[str, Any]:
    return {
        "anthropic_version": "bedrock-2023-05-31",
        "max_tokens": max_tokens,
        "temperature": temperature,
        "top_p": top_p,
        "messages": [{"role": "user", "content": [{"type": "text", "text": prompt}]}],
    }


def _invoke_bedrock(prompt: str, max_tokens: int, temperature: float, top_p: float) -> Dict[str, Any]:
    if DRY_RUN:
        return {
            "output": "[dry-run] no model call issued",
            "completion_tokens": 0,
            "prompt_tokens": 0,
            "raw": {},
        }

    payload = _build_payload(prompt, max_tokens, temperature, top_p)
    response = bedrock.invoke_model(modelId=MODEL_ID, body=json.dumps(payload).encode("utf-8"))
    body = json.loads(response["body"].read())
    content = body.get("content", [])
    text = content[0]["text"] if content and isinstance(content[0], dict) else ""
    usage = body.get("usage", {})
    return {
        "output": text,
        "completion_tokens": usage.get("output_tokens"),
        "prompt_tokens": usage.get("input_tokens"),
        "raw": body,
    }


def _write_s3(key: str, document: Dict[str, Any]) -> None:
    s3.put_object(
        Bucket=OUTPUT_BUCKET,
        Key=key,
        Body=json.dumps(document).encode("utf-8"),
        ContentType="application/json",
    )


def _process_record(record: Dict[str, Any]) -> None:
    start = time.time()
    payload = _parse_message(record["body"])
    prompt = payload["prompt"]
    max_tokens = int(payload.get("max_tokens", MAX_TOKENS))
    temperature = float(payload.get("temperature", 0.3))
    top_p = float(payload.get("top_p", 0.9))

    invocation = _invoke_bedrock(prompt, max_tokens, temperature, top_p)

    result = {
        "request_id": str(uuid.uuid4()),
        "model_id": MODEL_ID,
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "prompt": prompt,
        "output": invocation["output"],
        "usage": {
            "prompt_tokens": invocation.get("prompt_tokens"),
            "completion_tokens": invocation.get("completion_tokens"),
        },
        "metadata": payload.get("metadata", {}),
        "duration_ms": int((time.time() - start) * 1000),
        "dry_run": DRY_RUN,
    }

    key = f"{OUTPUT_PREFIX}/{result['request_id']}.json"
    _write_s3(key, result)
    logger.info(
        "Stored result to s3://%s/%s (dry_run=%s, duration_ms=%s)",
        OUTPUT_BUCKET,
        key,
        DRY_RUN,
        result["duration_ms"],
    )


def handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    failures: List[Dict[str, str]] = []
    records: Iterable[Dict[str, Any]] = event.get("Records", [])

    for record in records:
        try:
            _process_record(record)
        except Exception as exc:  # keep DLQ flow intact
            logger.exception("Failed to process messageId=%s: %s", record.get("messageId"), exc)
            failures.append({"itemIdentifier": record.get("messageId", "unknown")})

    # Partial batch response allows successful messages to be deleted while failures retry.
    return {"batchItemFailures": failures}
