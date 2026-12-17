#!/usr/bin/env bash
set -euo pipefail

# Reinstall locked skills from ~/.agents/.skill-lock.json (or dotfiles copy)
# without vendoring unlocked skills into git.

DOTFILES_DIR="$(cd "$(dirname "$0")/.." && pwd)"
LOCKFILE="${1:-$HOME/.agents/.skill-lock.json}"

if [[ ! -f "$LOCKFILE" ]]; then
  LOCKFILE="$DOTFILES_DIR/agents/.skill-lock.json"
fi

if [[ ! -f "$LOCKFILE" ]]; then
  echo "No .skill-lock.json found at $LOCKFILE" >&2
  exit 1
fi

if command -v bunx >/dev/null 2>&1; then
  RUNNER=(bunx skills)
elif command -v npx >/dev/null 2>&1; then
  RUNNER=(npx -y skills)
else
  echo "Neither bunx nor npx is available; install Bun or Node first." >&2
  exit 1
fi

mkdir -p "$HOME/.agents/skills"

# Group missing skills by source repo so each repo is fetched once.
python3 - "$LOCKFILE" "$HOME/.agents/skills" <<'PY' | while IFS=$'\t' read -r source skills_csv; do
import json, os, sys
from collections import defaultdict

lock_path, skills_dir = sys.argv[1], sys.argv[2]
data = json.load(open(lock_path, encoding="utf-8"))
by_source = defaultdict(list)

for name, meta in sorted((data.get("skills") or {}).items()):
    if os.path.exists(os.path.join(skills_dir, name, "SKILL.md")):
        continue
    src = meta.get("source") or meta.get("sourceUrl")
    if not src:
        continue
    by_source[src].append(name)

for src, names in by_source.items():
    print(f"{src}\t{','.join(names)}")
PY
  [[ -z "$source" ]] && continue
  IFS=',' read -r -a skill_names <<< "$skills_csv"
  args=(add "$source" -g -y)
  for name in "${skill_names[@]}"; do
    args+=(--skill "$name")
  done
  echo "[+] Installing locked skills from $source: ${skill_names[*]}"
  "${RUNNER[@]}" "${args[@]}" < /dev/null || echo "[!] Warning: failed to install skills from $source" >&2
done

echo "[+] Locked skills check complete."
