from pathlib import Path
import sys
import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.append(str(ROOT / "modules/05-async-bedrock-sqs-worker/code"))

import worker  # noqa: E402


def test_parse_message_requires_prompt():
    with pytest.raises(ValueError):
        worker._parse_message('{"foo":"bar"}')


def test_parse_message_returns_payload():
    payload = worker._parse_message('{"prompt": "hello"}')
    assert payload["prompt"] == "hello"


def test_build_payload_contains_prompt():
    payload = worker._build_payload("hello", 10, 0.2, 0.8)
    assert "messages" in payload
    assert payload["messages"][0]["content"][0]["text"].startswith("hello")
