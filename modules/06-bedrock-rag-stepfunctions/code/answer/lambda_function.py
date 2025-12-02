"""
Answer Lambda: fetches top chunks from DynamoDB and calls Bedrock with citations.

Input event from Step Functions:
{
  "question": "text",
  "doc_id": "<from ingest>",
  "top_k": 3
}
"""

import json
import logging
import os
import time
import uuid
from typing import Dict, List

import boto3

LOG_LEVEL = os.environ.get("LOG_LEVEL", "INFO").upper()
TABLE_NAME = os.environ["TABLE_NAME"]
MODEL_ID = os.environ.get("MODEL_ID", "anthropic.claude-3-haiku-20240307")
OUTPUT_BUCKET = os.environ["OUTPUT_BUCKET"]
OUTPUT_PREFIX = os.environ.get("OUTPUT_PREFIX", "answers")
TOP_K = int(os.environ.get("TOP_K", "3"))

logger = logging.getLogger()
logger.setLevel(LOG_LEVEL)

dynamodb = boto3.client("dynamodb")
bedrock = boto3.client("bedrock-runtime")
s3 = boto3.client("s3")


def _query_chunks(doc_id: str, top_k: int) -> List[Dict]:
    resp = dynamodb.query(
        TableName=TABLE_NAME,
        KeyConditionExpression="doc_id = :d",
        ExpressionAttributeValues={":d": {"S": doc_id}},
        Limit=top_k,
        ScanIndexForward=True,
    )
    return resp.get("Items", [])


def _to_context(chunks: List[Dict]) -> str:
    texts = []
    for item in chunks:
        text = item["text"]["S"]
        cid = item["chunk_id"]["S"]
        texts.append(f"[{cid}] {text}")
    return "\n\n".join(texts)


def _build_payload(question: str, context: str) -> Dict:
    prompt = (
        "You are a helpful assistant. Answer using only the provided context. "
        "Cite chunk IDs in square brackets."
    )
    return {
        "anthropic_version": "bedrock-2023-05-31",
        "max_tokens": 512,
        "temperature": 0.2,
        "messages": [
            {"role": "user", "content": [{"type": "text", "text": f"{prompt}\n\nContext:\n{context}\n\nQuestion: {question}"}]}
        ],
    }


def handler(event: Dict, context) -> Dict:
    question = event.get("question")
    if not question:
        raise ValueError("question is required")
    doc_id = event.get("doc_id")
    if not doc_id:
        raise ValueError("doc_id is required")

    top_k = int(event.get("top_k", TOP_K))
    started = time.time()

    items = _query_chunks(doc_id, top_k)
    context_text = _to_context(items)

    payload = _build_payload(question, context_text)
    response = bedrock.invoke_model(modelId=MODEL_ID, body=json.dumps(payload).encode("utf-8"))
    body = json.loads(response["body"].read())
    content = body.get("content", [])
    text = content[0]["text"] if content and isinstance(content[0], dict) else ""
    usage = body.get("usage", {})

    result = {
        "request_id": str(uuid.uuid4()),
        "doc_id": doc_id,
        "question": question,
        "answer": text,
        "usage": {
          "prompt_tokens": usage.get("input_tokens"),
          "completion_tokens": usage.get("output_tokens"),
        },
        "chunks_used": len(items),
        "duration_ms": int((time.time() - started) * 1000),
    }

    key = f"{OUTPUT_PREFIX}/{result['request_id']}.json"
    s3.put_object(
        Bucket=OUTPUT_BUCKET,
        Key=key,
        Body=json.dumps(result).encode("utf-8"),
        ContentType="application/json",
    )

    logger.info(
        "Answered question for doc_id=%s, stored s3://%s/%s, duration_ms=%s",
        doc_id,
        OUTPUT_BUCKET,
        key,
        result["duration_ms"],
    )
    return result
