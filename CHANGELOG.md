# Changelog

## 2026-12-25 — initial commit

- Ollama provider setup kit for OpenClaw with a 1M context window.
- `config/ollama-cloud-1m.json`: hosted provider (`https://ollama.com`), `deepseek-v4.1-flash` at 1 000 000 tokens, `minimax-m3.1-flash` at 976 000 tokens, API key as placeholder only.
- `config/local-ollama.json`: local provider (`http://127.0.0.1:11434`) with two chat models and one embedding model.
- `config/agents-1m-example.json`: `agents.defaults` / `agents.entries` wiring for `model`, `subagents.model` and `utilityModel`, plus fallback chain.
- `README.md`: purpose, prerequisites, config merge, model choice, verification, quota/region notes, local fallback.
- MIT license, © 2026 Sven Hotzkow.
