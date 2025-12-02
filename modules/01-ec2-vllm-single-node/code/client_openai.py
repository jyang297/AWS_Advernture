"""
Minimal OpenAI-compatible client for a self-hosted vLLM endpoint.
Run after the server is up: python client_openai.py --host http://<public-dns>:8000
"""
import argparse
from openai import OpenAI


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", required=True, help="Base URL of the vLLM OpenAI endpoint (e.g., http://PUBLIC_DNS:8000)")
    parser.add_argument("--model", default="meta-llama/Meta-Llama-3-8B-Instruct", help="Model name passed to the endpoint")
    parser.add_argument("--prompt", default="Give me two AWS cost-optimization tips for GPU inference workloads.", help="Prompt to send")
    args = parser.parse_args()

    client = OpenAI(base_url=f"{args.host}/v1", api_key="not-used")

    resp = client.chat.completions.create(
        model=args.model,
        messages=[{"role": "user", "content": args.prompt}],
        temperature=0.4,
        max_tokens=200,
    )
    print(resp.choices[0].message.content)


if __name__ == "__main__":
    main()
