from importlib import util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _load_module(path: Path, name: str):
    spec = util.spec_from_file_location(name, path)
    module = util.module_from_spec(spec)
    assert spec and spec.loader
    spec.loader.exec_module(module)  # type: ignore[attr-defined]
    return module


ingest_fn = _load_module(
    ROOT / "modules/06-bedrock-rag-stepfunctions/code/ingest/lambda_function.py",
    "ingest_lambda",
)
answer_fn = _load_module(
    ROOT / "modules/06-bedrock-rag-stepfunctions/code/answer/lambda_function.py",
    "answer_lambda",
)


def test_chunking_respects_size(monkeypatch):
    text = "a" * 10
    chunks = ingest_fn._chunk_text(text, 4)
    assert chunks == ["aaaa", "aaaa", "aa"]


def test_to_context_formats_chunks():
    items = [
        {"text": {"S": "hello"}, "chunk_id": {"S": "000001"}},
        {"text": {"S": "world"}, "chunk_id": {"S": "000002"}},
    ]
    context = answer_fn._to_context(items)
    assert "[000001]" in context
    assert "hello" in context
    assert "world" in context
