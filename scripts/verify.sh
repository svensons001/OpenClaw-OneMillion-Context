#!/usr/bin/env bash
# verify.sh — check that the Ollama Cloud 1M setup is actually in effect.
#
# Checks:
#   1. provider plugin is present and enabled
#   2. configured default / fallback / utility / subagent models and their contextTokens
#   3. one live round-trip through the Gateway ("Say exactly: OK")
#
# Read-only: changes nothing, prints a small report table.
# Options: --no-live   skip the live call (no API usage)
# Exit code 0 = all checks passed, 1 = at least one check failed.

set -uo pipefail

MODEL=${MODEL:-ollama-cloud/deepseek-v4.1-flash}
LIVE=1
for arg in "$@"; do
  case "$arg" in
    --no-live) LIVE=0 ;;
    -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  esac
done

FAILED=0
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

pass(){ printf '  %-22s \033[32mPASS\033[0m  %s\n' "$1" "${2:-}"; }
fail(){ printf '  %-22s \033[31mFAIL\033[0m  %s\n' "$1" "${2:-}"; FAILED=1; }
info(){ printf '  %-22s info   %s\n' "$1" "${2:-}"; }

echo
echo "OpenClaw Ollama 1M kit — verification"
echo "-------------------------------------"

# 1. plugin -----------------------------------------------------------------
if openclaw plugins list --json 2>/dev/null >"$tmp.plugins"; then
  pline=$(python3 - "$tmp.plugins" <<'PY'
import json, sys
try:
    data = json.load(open(sys.argv[1]))
except Exception:
    sys.exit(1)
items = data if isinstance(data, list) else data.get("plugins", data.get("entries", []))
for it in items if isinstance(items, list) else []:
    name = str(it.get("name") or it.get("package") or it.get("id") or "")
    if "ollama" in name.lower():
        state = it.get("enabled", it.get("status", "?"))
        ver = it.get("version", "")
        print("%s | %s | %s" % (name, state, ver))
        raise SystemExit(0)
raise SystemExit(1)
PY
)
  if [ -n "$pline" ]; then pass "provider plugin" "$pline"; else fail "provider plugin" "ollama provider not found in plugin list"; fi
else
  fail "provider plugin" "openclaw plugins list --json failed"
fi
rm -f "$tmp.plugins"

# 2. models / windows -------------------------------------------------------
if openclaw models --status-json >"$tmp" 2>/dev/null && [ -s "$tmp" ]; then
  python3 - "$tmp" <<'PY'
import json, sys

status = json.load(open(sys.argv[1]))
failed = []

def row(ok, label, value):
    tag = "\033[32mPASS\033[0m" if ok else "\033[31mFAIL\033[0m"
    print("  %-22s %s  %s" % (label, tag, value if value is not None else "not configured"))
    if not ok:
        failed.append(label)

default = status.get("defaultModel")
resolved = status.get("resolvedDefault") or default
row(bool(default), "default model", default if not resolved or resolved == default else "%s -> %s" % (default, resolved))

fbs = status.get("fallbacks") or []
row(bool(fbs), "fallbacks", ", ".join(fbs) if fbs else "none configured")

util = status.get("utilityModel")
util_ref = util.get("ref") if isinstance(util, dict) else util
row(bool(util_ref), "utility model", util_ref)

allowed = status.get("allowed")
if allowed:
    ok = not default or default in allowed
    print("  %-22s %s  %s" % ("policy allowlist", "\033[32mPASS\033[0m" if ok else "\033[31mFAIL\033[0m",
                              "%d entries, default %s" % (len(allowed), "allowed" if ok else "NOT allowed")))
    if not ok:
        failed.append("policy allowlist")
else:
    print("  %-22s info    %s" % ("policy allowlist", "no allowlist set"))

# config-level window + subagent wiring
cfg_path = status.get("configPath")
try:
    cfg = json.load(open(cfg_path))
except Exception:
    cfg = {}
defaults = cfg.get("agents", {}).get("defaults", {})
sub_model = (defaults.get("subagents") or {}).get("model")
row(bool(sub_model), "subagents model", sub_model)

provs = cfg.get("models", {}).get("providers", {})
cloud = provs.get("ollama-cloud")
if isinstance(cloud, dict):
    for m in cloud.get("models", []):
        if isinstance(m, dict) and m.get("id") in ("deepseek-v4.1-flash", "minimax-m3.1-flash"):
            print("  %-22s info   %s: contextWindow=%s contextTokens=%s"
                  % ("window", m.get("id"), m.get("contextWindow"), m.get("contextTokens")))
    big = [m for m in cloud.get("models", []) if isinstance(m, dict) and (m.get("contextTokens") or 0) >= 500000]
    row(bool(big), "1M-capable entry", "%d model(s)" % len(big) if big else "none with contextTokens >= 500k")
else:
    row(False, "provider block", "ollama-cloud not found in %s" % cfg_path)

sys.exit(0 if not failed else 3)
PY
  [ $? -eq 0 ] || FAILED=1
else
  fail "models --status-json" "no output (Gateway running? model configured?)"
fi

# 3. live round-trip --------------------------------------------------------
if [ "$LIVE" -eq 0 ]; then
  info "live call" "SKIP (--no-live)"
else
  echo -n "  live call ($MODEL) ... "
  if out=$(openclaw agent --model "$MODEL" --message 'Say exactly: OK' 2>&1); then
    if printf '%s' "$out" | grep -q 'OK'; then
      printf '\033[32mPASS\033[0m  reply: %s\n' "$(printf '%s' "$out" | tr '\n' ' ' | cut -c1-60)"
    else
      printf '\033[31mFAIL\033[0m  no "OK" in reply: %s\n' "$(printf '%s' "$out" | tr '\n' ' ' | cut -c1-60)"
      FAILED=1
    fi
  else
    printf '\033[31mFAIL\033[0m  call failed: %s\n' "$(printf '%s' "$out" | tr '\n' ' ' | cut -c1-100)"
    FAILED=1
  fi
fi

echo
if [ "$FAILED" -eq 0 ]; then
  echo "result: all checks passed"
else
  echo "result: at least one check failed — see docs/troubleshooting.md"
fi
echo
exit "$FAILED"
