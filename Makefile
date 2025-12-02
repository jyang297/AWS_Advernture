PYTHONPATH := modules/04-bedrock-serverless-api/code:modules/05-async-bedrock-sqs-worker/code:modules/06-bedrock-rag-stepfunctions/code/ingest:modules/06-bedrock-rag-stepfunctions/code/answer

.PHONY: lint test fmt

lint:
	python -m ruff check modules/04-bedrock-serverless-api/code modules/05-async-bedrock-sqs-worker/code modules/06-bedrock-rag-stepfunctions/code

test:
	PYTHONPATH=$(PYTHONPATH) pytest -q

fmt:
	python -m ruff format modules/04-bedrock-serverless-api/code modules/05-async-bedrock-sqs-worker/code modules/06-bedrock-rag-stepfunctions/code
