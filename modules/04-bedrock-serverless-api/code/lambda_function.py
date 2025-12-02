"""
Simple Bedrock text generation Lambda.

- Expects HTTP API v2 payloads (proxy integration).
- Uses Anthropic messages format by default; swap MODEL_ID for other providers and adjust the request payload accordingly.
- Designed for clarity rather than maximum throughput; keep the timeout aligned with API Gateway limits.
"""

import json
import logging
import os
import time
import uuid
from typing import Any, Dict, Tuple

import boto3

MODEL_ID = os.environ.get("MODEL_ID", "anthropic.claude-3-haiku-20240307")
TEMPERATURE = float(os.environ.get("TEMPERATURE", "0.3"))
TOP_P = float(os.environ.get("TOP_P", "0.9"))
LOG_LEVEL = os.environ.get("LOG_LEVEL", "INFO").upper()

logger = logging.getLogger()
logger.setLevel(LOG_LEVEL)

bedrock = boto3.client("bedrock-runtime")


def _parse_request(event: Dict[str, Any]) -> Tuple[str, int, float, float]:
    """Extract prompt and optional tuning params."""
    body = {}
    if "body" in event and event["body"]:
        try:
            body = json.loads(event["body"])
        except json.JSONDecodeError:
            raise ValueError("Request body must be valid JSON")

    prompt = body.get("prompt", "Say hello from AWS Adventure.")
    max_tokens = int(body.get("max_tokens", 256))
    temperature = float(body.get("temperature", TEMPERATURE))
    top_p = float(body.get("top_p", TOP_P))
    return prompt, max_tokens, temperature, top_p


def _build_anthropic_payload(
    prompt: str, max_tokens: int, temperature: float, top_p: float
) -> Dict[str, Any]:
    return {
        "anthropic_version": "bedrock-2023-05-31",
        "max_tokens": max_tokens,
        "temperature": temperature,
        "top_p": top_p,
        "messages": [
            {
                "role": "user",
                "content": [{"type": "text", "text": prompt}],
            }
        ],
    }


def handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    request_id = str(uuid.uuid4())
    started = time.time()

    try:
        prompt, max_tokens, temperature, top_p = _parse_request(event)
    except ValueError as exc:
        logger.warning("Validation failed: %s", exc)
        return {
            "statusCode": 400,
            "headers": {"Content-Type": "application/json"},
            "body": json.dumps({"error": str(exc), "request_id": request_id}),
        }

    payload = _build_anthropic_payload(prompt, max_tokens, temperature, top_p)
    logger.info(
        "Invoking Bedrock model %s (req=%s, max_tokens=%s, temp=%.2f, top_p=%.2f)",
        MODEL_ID,
        request_id,
        max_tokens,
        temperature,
        top_p,
    )

    try:
        response = bedrock.invoke_model(
            modelId=MODEL_ID, body=json.dumps(payload).encode("utf-8")
        )
        body = json.loads(response["body"].read())
        content = body.get("content", [])
        text = (
            content[0]["text"] if content and isinstance(content[0], dict) else ""
        )
    except Exception as exc:  # broad catch to surface Bedrock/SDK issues cleanly
        logger.exception("Bedrock invocation failed: %s", exc)
        return {
            "statusCode": 502,
            "headers": {"Content-Type": "application/json"},
            "body": json.dumps(
                {
                    "error": "Model invocation failed; check logs",
                    "request_id": request_id,
                }
            ),
        }

    duration_ms = int((time.time() - started) * 1000)
    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(
            {
                "request_id": request_id,
                "model_id": MODEL_ID,
                "latency_ms": duration_ms,
                "prompt_tokens": body.get("usage", {}).get("input_tokens"),
                "completion_tokens": body.get("usage", {}).get("output_tokens"),
                "output": text,
            }
        ),
    }
