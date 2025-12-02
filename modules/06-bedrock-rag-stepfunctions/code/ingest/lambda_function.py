"""
Ingest Lambda: fetches an object from S3, chunks text, and writes items to DynamoDB.

Input event from Step Functions:
{
  "document_key": "docs/sample.txt",
  "bucket": "<optional override>"
}
"""

import json
import logging
import os
import uuid
from typing import Dict, List

import boto3

LOG_LEVEL = os.environ.get("LOG_LEVEL", "INFO").upper()
TABLE_NAME = os.environ["TABLE_NAME"]
CHUNK_SIZE = int(os.environ.get("CHUNK_SIZE", "1200"))

logger = logging.getLogger()
logger.setLevel(LOG_LEVEL)

s3 = boto3.client("s3")
dynamodb = boto3.client("dynamodb")


def _get_object(bucket: str, key: str) -> str:
    resp = s3.get_object(Bucket=bucket, Key=key)
    body = resp["Body"].read().decode("utf-8")
    return body


def _chunk_text(text: str, size: int) -> List[str]:
    return [text[i : i + size] for i in range(0, len(text), size)]


def handler(event: Dict, context) -> Dict:
    bucket = event.get("bucket") or os.environ.get("BUCKET_OVERRIDE")
    if not bucket:
        raise ValueError("bucket not provided; set in event or env BUCKET_OVERRIDE")
    key = event["document_key"]

    doc_id = str(uuid.uuid4())
    content = _get_object(bucket, key)
    chunks = _chunk_text(content, CHUNK_SIZE)

    items = []
    for idx, chunk in enumerate(chunks):
        items.append(
            {
                "PutRequest": {
                    "Item": {
                        "doc_id": {"S": doc_id},
                        "chunk_id": {"S": f"{idx:06d}"},
                        "text": {"S": chunk},
                        "source_key": {"S": key},
                    }
                }
            }
        )

    # Batch write in groups of 25
    for i in range(0, len(items), 25):
        batch = items[i : i + 25]
        dynamodb.batch_write_item(RequestItems={TABLE_NAME: batch})

    logger.info("Ingested %s chunks for key=%s", len(chunks), key)
    return {"doc_id": doc_id, "chunks": len(chunks), "table": TABLE_NAME}
