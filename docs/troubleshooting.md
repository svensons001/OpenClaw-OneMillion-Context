# Troubleshooting

Short, symptom-first notes for this kit. Check `openclaw models --status-json` and the Gateway log
before changing config — most of these are configuration, not bugs.

## 429 — quota / rate limit

**Symptom:** requests fail with `429`, `rate limit`, or `quota exceeded`.

- Hosted usage is metered per account. Check the remaining quota in your Ollama dashboard.
- A 429 is not a config error: retrying immediately makes it worse. OpenClaw moves on to the next
  entry in the agent's `fallbacks` list — make sure that list is set (see `config/agents-1m-example.json`).
- Large `contextTokens` values make every turn expensive. Lower `contextTokens` (e.g. 200 000) if you
  routinely hit the limit.

## 402 — billing / payment required

**Symptom:** `402`, `payment required`, `insufficient credit`.

- The account behind the API key has no active plan or credit. That is account-side only; nothing in
  this kit changes it.
- After topping up, re-run `./scripts/verify.sh`.

## `model not found` / `unknown model`

**Symptom:** the provider answers with an error naming the model id.

- Model references are always `<provider>/<model-id>` — e.g. `ollama-cloud/deepseek-v4.1-flash`.
  A bare `deepseek-v4.1-flash` may resolve against the wrong provider.
- The model must exist in the provider's catalog: hosted models are not available offline, and a
  hosted model id is not automatically valid for a different provider entry.
- Verify what OpenClaw thinks is configured:

  ```bash
  openclaw models list --provider ollama-cloud
  ```

## `contextTokens` vs `contextWindow`

- `contextWindow` — what the model accepts. `contextTokens` — how much OpenClaw actually sends.
- If a setting "does not take effect", the effective window is the **smallest** of: your
  `contextTokens`, the model's `contextWindow`, and any host-level cap. A value larger than the model
  supports is silently clamped.
- Symptoms of an over-large value: very slow turns, 429s, truncation warnings. Symptoms of a too-small
  value: the agent compacts early and forgets earlier context.

## Model not allowed by `modelPolicy`

**Symptom:** the model is configured but requests are refused with a policy message.

- If `modelPolicy.allow` (or an equivalent allowlist) is set, only listed models may run. Add the exact
  reference, e.g. `ollama-cloud/deepseek-v4.1-flash`.
- Policy is evaluated per agent; a model allowed for `main` is not automatically allowed for subagents.

## Plugin not enabled

**Symptom:** `openclaw plugins list` shows no `ollama` entry, or provider is `disabled`.

```bash
openclaw plugins list | grep ollama     # expect: @openclaw/ollama-provider  enabled
```

- The provider ships bundled and is enabled by default. If it is disabled, enable it in the plugin
  settings of your config and restart the Gateway.
- A stale `plugins.entries` override from an older install can keep it disabled.

## Gateway restart needed

**Symptom:** config looks right, but nothing changes; or `verify.sh` reports old values.

- Provider and agent changes are read at Gateway start. After editing the config:

  ```bash
  openclaw gateway restart
  ```

- If the restart itself fails, check the Gateway log first — a broken JSON config (trailing comma,
  duplicated key) prevents startup. `config.json.bak-*` files created by `scripts/install.sh` are the
  fast way back.
