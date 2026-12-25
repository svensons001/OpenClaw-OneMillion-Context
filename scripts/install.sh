#!/usr/bin/env bash
# install.sh — merge the config fragments of this kit into the local OpenClaw config.
#
# Usage:
#   ./scripts/install.sh            # merge (creates a timestamped backup first)
#   ./scripts/install.sh --dry-run  # show what would change, touch nothing
#
# What it does:
#   * merges config/ollama-cloud-1m.json  -> models.providers.ollama-cloud
#   * merges config/agents-1m-example.json -> agents.defaults.model / .utilityModel / .subagents.model
#   * never touches an existing apiKey / credential reference
#   * writes a timestamped backup next to the config before changing anything
#   * prints the resulting diff and reminds you to restart the Gateway
#
# No secrets are read, written or printed by this script.

set -euo pipefail

DRY_RUN=0
for arg in "$@"; do
  case "$arg" in
    --dry-run|-n) DRY_RUN=1 ;;
    -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
KIT_DIR=$(cd -- "$SCRIPT_DIR/.." && pwd)
CFG=${OPENCLAW_CONFIG:-$HOME/.openclaw/openclaw.json}

for f in "$KIT_DIR/config/ollama-cloud-1m.json" "$KIT_DIR/config/agents-1m-example.json"; do
  [ -f "$f" ] || { echo "missing fragment: $f" >&2; exit 1; }
done
[ -f "$CFG" ] || { echo "config not found: $CFG" >&2; echo "set OPENCLAW_CONFIG to point at your openclaw.json" >&2; exit 1; }
command -v python3 >/dev/null || { echo "python3 required" >&2; exit 1; }

BACKUP=""
if [ "$DRY_RUN" -eq 0 ]; then
  BACKUP="$CFG.bak-$(date +%Y%m%d-%H%M%S)"
  cp -p "$CFG" "$BACKUP"
  echo "backup: $BACKUP"
fi

python3 - "$CFG" "$KIT_DIR/config/ollama-cloud-1m.json" "$KIT_DIR/config/agents-1m-example.json" "$DRY_RUN" <<'PY'
import json, sys, copy, difflib

cfg_path, prov_path, agents_path, dry = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] == "1"

with open(cfg_path, encoding="utf-8") as fh:
    cfg = json.load(fh)
with open(prov_path, encoding="utf-8") as fh:
    prov_frag = json.load(fh)
with open(agents_path, encoding="utf-8") as fh:
    agents_frag = json.load(fh)

before = copy.deepcopy(cfg)
changes = []

# --- provider block -------------------------------------------------------
providers = cfg.setdefault("models", {}).setdefault("providers", {})
new_prov = copy.deepcopy(prov_frag["ollama-cloud"])

existing = providers.get("ollama-cloud", {})
if "apiKey" in existing and existing["apiKey"] not in (None, ""):
    # keep whatever is already configured (store reference, env string, plain key)
    new_prov["apiKey"] = existing["apiKey"]
    changes.append("models.providers.ollama-cloud: kept existing apiKey")
else:
    new_prov.pop("apiKey", None)
    changes.append("models.providers.ollama-cloud: no apiKey in config yet — add one with `openclaw models auth add ollama-cloud`")

# merge models by id: keep everything already configured, add/refresh the kit entries
merged_models = []
seen = set()
frag_models = {m.get("id"): m for m in new_prov.get("models", []) if isinstance(m, dict)}
for m in existing.get("models", []):
    mid = m.get("id")
    if mid in frag_models:
        merged_models.append(copy.deepcopy(frag_models.pop(mid)))
        changes.append("models.providers.ollama-cloud: updated model %s" % mid)
    else:
        merged_models.append(m)
        changes.append("models.providers.ollama-cloud: kept model %s" % mid)
for mid, m in frag_models.items():
    merged_models.append(m)
    changes.append("models.providers.ollama-cloud: added model %s" % mid)
new_prov["models"] = merged_models

if not existing:
    changes.append("models.providers.ollama-cloud: provider added (%d models)" % len(merged_models))
providers["ollama-cloud"] = new_prov

# --- agent wiring ---------------------------------------------------------
defaults = cfg.setdefault("agents", {}).setdefault("defaults", {})
frag_defaults = agents_frag.get("agents", {}).get("defaults", {})
for key in ("model", "utilityModel"):
    if key in frag_defaults:
        if defaults.get(key) != frag_defaults[key]:
            changes.append("agents.defaults.%s: set" % key)
        defaults[key] = copy.deepcopy(frag_defaults[key])

sub_frag = frag_defaults.get("subagents", {})
if sub_frag:
    sub = defaults.setdefault("subagents", {})
    for key, value in sub_frag.items():
        if sub.get(key) != value:
            changes.append("agents.defaults.subagents.%s: set" % key)
        sub[key] = value

if cfg == before:
    print("no changes — config already matches the kit")
    sys.exit(0)

diff = difflib.unified_diff(
    json.dumps(before, indent=2, sort_keys=True).splitlines(),
    json.dumps(cfg, indent=2, sort_keys=True).splitlines(),
    fromfile=cfg_path, tofile=cfg_path + " (new)", lineterm="", n=2,
)
print("\n".join(changes))
print()
print("\n".join(diff))

if dry:
    print("\n[dry-run] nothing written")
    sys.exit(0)

tmp = cfg_path + ".tmp"
with open(tmp, "w", encoding="utf-8") as fh:
    json.dump(cfg, fh, indent=2, ensure_ascii=False)
    fh.write("\n")
import os, shutil, stat
shutil.copymode(cfg_path, tmp)
os.replace(tmp, cfg_path)
print("\nwritten: %s" % cfg_path)
PY

if [ "$DRY_RUN" -eq 0 ]; then
  echo
  echo "next: openclaw gateway restart"
  echo "then: ./scripts/verify.sh"
else
  echo
  echo "[dry-run] no backup written, config untouched"
fi
