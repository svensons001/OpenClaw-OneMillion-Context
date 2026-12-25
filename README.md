# OpenClaw One Million Context

> **Status: experimental.** This kit is a work-in-progress snapshot, not a supported product.
> Treat it as a starting point and verify everything against your own instance. Note that the
> author additionally runs local models alongside the cloud models described here, so the
> cloud-only configuration shown below is one possible setup, not the whole picture.
>
> The fragments and the provider reference code were extracted from a running production OpenClaw
> instance — they come from daily use, not from a synthetic lab environment.

Setup kit for running **OpenClaw** against **Ollama Cloud** at a **1,000,000-token context window**.

- Provider API: `api: "ollama"` (bundled `@openclaw/ollama-provider`)
- Endpoint: `https://ollama.com`
- Models: `deepseek-v4.1-flash` (1 000 000 tokens), `minimax-m3.1-flash` (976 000 tokens)

## What it is

The context window is not a plugin setting — it is a property of the model entry in your config, and
only the hosted models below reach seven figures. This repository collects the pieces needed to get
there and to prove it worked:

| Path | Purpose |
| --- | --- |
| `config/ollama-cloud-1m.json` | provider block for Ollama Cloud with the two large-window models |
| `config/agents-1m-example.json` | wiring for `agents.defaults.model`, `.utilityModel`, `.subagents.model` |
| `scripts/install.sh` | merges the fragments into your config (with backup and `--dry-run`) |
| `scripts/verify.sh` | checks plugin, model wiring, windows and one live round-trip |
| `docs/troubleshooting.md` | symptom-first fixes: 429, 402, model not found, policy, restart |
| `plugin/` | bundled Ollama provider code, included as reference |

## Requirements

- OpenClaw 2026.12.x with the bundled `@openclaw/ollama-provider` (enabled by default)
- An Ollama Cloud account and API key (create it at <https://ollama.com> → account settings)
- `python3` for the helper scripts, `bash` 4+

## Quickstart

```bash
git clone <this-repo>            # private
cd OpenClaw-OneMillion-Context

openclaw plugins list | grep ollama      # expect: @openclaw/ollama-provider  enabled
openclaw models auth add ollama-cloud    # store the API key (masked, outside the config file)

./scripts/install.sh --dry-run           # show the diff first
./scripts/install.sh                     # writes a timestamped backup, then merges

openclaw gateway restart
./scripts/verify.sh                      # plugin, wiring, windows, live call
```

`install.sh` never writes an API key. If your config already has one for `ollama-cloud`, it is left
exactly as it is; if not, the provider block is merged without a key and the script tells you to add
one via `openclaw models auth add`.

## Config fragments

Both files are **fragments** — merge them under `models.providers` and `agents`, do not replace your
config with them. `install.sh` does that merge for you; the snippets below show what ends up where.

```jsonc
{
  "models": {
    "providers": {
      "ollama-cloud": {
        "baseUrl": "https://ollama.com",
        "api": "ollama",
        "apiKey": "${OLLAMA_API_KEY}",   // placeholder only
        "models": [
          { "id": "deepseek-v4.1-flash", "contextWindow": 1000000, "contextTokens": 1000000, "maxTokens": 8192 },
          { "id": "minimax-m3.1-flash",  "contextWindow": 976000,  "contextTokens": 976000,  "maxTokens": 8192 }
        ]
      }
    }
  }
}
```

```jsonc
{
  "agents": {
    "defaults": {
      "model": {
        "primary": "ollama-cloud/deepseek-v4.1-flash",
        "fallbacks": ["ollama-cloud/minimax-m3.1-flash"]
      },
      "subagents": { "model": "ollama-cloud/deepseek-v4.1-flash" },
      "utilityModel": {
        "primary": "ollama-cloud/deepseek-v4.1-flash",
        "fallbacks": ["ollama-cloud/minimax-m3.1-flash"]
      }
    }
  }
}
```

`contextWindow` is what the model accepts; `contextTokens` is how much OpenClaw actually sends. Keep
them equal only if you really need the full window — every token costs latency and quota, and
`maxTokens` (output) is separate and much smaller. A `contextTokens` well below the window is the
pragmatic default for long documents.

## Verify

```bash
openclaw models --status-json | jq '.providers // .'
openclaw models list --provider ollama-cloud
./scripts/verify.sh
```

`verify.sh` prints a small table: provider plugin, default/utility/subagent model, the window values,
and the result of one live call (`Say exactly: OK`). Exit code 0 means everything passed.

Manual smoke test:

```bash
openclaw agent --model ollama-cloud/deepseek-v4.1-flash --message "Say exactly: OK"
```

If the model answers but long inputs get truncated, compare `contextTokens` in the status JSON with
your config value — the smallest of config, model limit and host cap wins.

## Troubleshooting

See [`docs/troubleshooting.md`](docs/troubleshooting.md) for the common cases:

- **429** — quota/rate limit; check the dashboard, rely on `fallbacks`, lower `contextTokens`
- **402** — billing/credit; account-side only
- **model not found** — wrong id or wrong provider prefix
- **`contextTokens` vs `contextWindow`** — which value wins
- **model not allowed by `modelPolicy`** — allowlist entries are exact references
- **plugin not enabled** — bundled provider disabled by a stale override
- **Gateway restart needed** — config is read at startup

## Help wanted

This kit works on one machine so far. Help testing and improving it is genuinely useful.

**Testing.** Linux is the reference platform — that is where this kit has been run. Windows and macOS
are untested, as are other OpenClaw versions and different combinations of cloud and local models.
Report what breaks, with the exact step, the command you ran, the error text and the relevant log lines;
`./scripts/verify.sh --no-live` output is a good starting point.

**Feedback.** Tell us what is missing, what is unclear, and which provider/model combinations actually
work for you. "The README assumes X, but my config does Y" is as valuable as a bug report.

**Contributions.** Improvements to `scripts/install.sh` and `scripts/verify.sh`, additional config
examples, documentation fixes and new entries for `docs/troubleshooting.md` are welcome.

Please open an issue in this repository rather than sending anything privately: a short description
plus the config excerpt with the key removed. Never paste an API key, and do not include anything you
would not want to see published.

## Experimental

This kit is a snapshot, not a product. Numbers were taken from one live instance on 2026-12-25 and
may drift with provider updates. The provider code under `plugin/` is bundled source included for
reference; it is not built, tested or patched here. If something behaves differently on your machine,
trust your instance, not this README.

> **Third-party code:** the provider sources in `plugin/` are a verbatim copy of the bundled
> `@openclaw/ollama-provider` and remain under their upstream MIT license and copyright. The
> repository `LICENSE` covers the kit around them (configs, scripts, docs).

## License and attribution

MIT License - Copyright (c) 2026 Sven Hotzkow

Based on the OpenClaw ollama-provider package (MIT). Provider code in `plugin/` is a verbatim copy of
the bundled plugin; third-party names and marks remain their owners' property.
