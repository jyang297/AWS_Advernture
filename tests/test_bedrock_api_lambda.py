from pathlib import Path
import sys
import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.append(str(ROOT / "modules/04-bedrock-serverless-api/code"))

import lambda_function  # noqa: E402


def test_parse_request_defaults():
    prompt, max_tokens, temperature, top_p = lambda_function._parse_request({})
    assert "Say hello" in prompt
    assert max_tokens == 256
    assert temperature == lambda_function.TEMPERATURE
    assert top_p == lambda_function.TOP_P


def test_parse_request_custom():
    event = {"body": '{"prompt":"hi","max_tokens":10,"temperature":0.5,"top_p":0.8}'}
    prompt, max_tokens, temperature, top_p = lambda_function._parse_request(event)
    assert prompt == "hi"
    assert max_tokens == 10
    assert temperature == 0.5
    assert top_p == 0.8


def test_parse_request_invalid_json():
    with pytest.raises(ValueError):
        lambda_function._parse_request({"body": "not-json"})
