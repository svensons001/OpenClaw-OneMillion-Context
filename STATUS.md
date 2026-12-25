# Status — 2026-12-25

| Item | Value |
| --- | --- |
| Purpose | Ollama provider setup kit for OpenClaw, 1M context window |
| Provider API | `api: "ollama"` (bundled `@openclaw/ollama-provider`) |
| Visibility | private |
| Credentials in repo | none — `${OLLAMA_API_KEY}` placeholder only |
| Hosted endpoint | `https://ollama.com` |
| Local endpoint | `http://127.0.0.1:11434` |
| Snapshot date | 2026-12-25 |

## Contents

| File | Notes |
| --- | --- |
| `config/ollama-cloud-1m.json` | provider block, 1M + 976k models, key placeholder |
| `config/local-ollama.json` | local provider, chat (27b / 7b) + embeddings |
| `config/agents-1m-example.json` | `agents.defaults` + `agents.entries` wiring |

## Model windows

| Provider | Model | contextWindow | contextTokens | maxTokens |
| --- | --- | --- | --- | --- |
| `ollama-cloud` | `deepseek-v4.1-flash` | 1 000 000 | 1 000 000 | 8192 |
| `ollama-cloud` | `minimax-m3.1-flash` | 976 000 | 976 000 | 8192 |
| `ollama` | `qwen3.8:27b` | 262 144 | 32 768 | 8192 |
| `ollama` | `mistral:7b` | 32 768 | 32 768 | 4096 |
| `ollama` | `nomic-embed-text` | 8 192 | 8 192 | — (embeddings) |

The 1M window is a cloud property. Local models are bounded by their own architecture and by host RAM/VRAM.

## Verification performed

- All three config fragments parse as valid JSON (`python3 -m json.tool`).
- Model ids, endpoints and window numbers taken from a live OpenClaw instance, not from documentation guesses.
- CLI commands referenced in the README were checked against `openclaw models --help`, `openclaw models list --help`, `openclaw models auth --help` and `openclaw agent --help`.
- Scanned the whole tree for API keys, personal access tokens and key values → none; only the documented placeholder.

## Known state / notes

- Hosted quota is account-side; an exhausted quota surfaces as 429/402 and ends in the configured `fallbacks` chain.
- `contextTokens` below `contextWindow` is the pragmatic setting for long documents; the full window is slow and costly per call.
- Local Ollama must be running for the `ollama` provider models; otherwise their entries simply fail over.
- Repository history: reduced to a **single commit** on 2026-12-25. The repository was re-created from scratch; earlier objects are not reachable any more. Any future change should again be squashed or amended if the single-commit layout is to be kept.
