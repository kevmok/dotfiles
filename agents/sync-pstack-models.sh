#!/usr/bin/env bash
set -euo pipefail

SRC="$HOME/.agents/pstack-models.md"
if [[ ! -f "$SRC" ]]; then
  echo "Missing canonical model sheet: $SRC" >&2
  exit 1
fi

copy_regular() {
  local dest="$1"
  mkdir -p "$(dirname "$dest")"
  if [[ -L "$dest" ]]; then
    rm "$dest"
  fi
  cp "$SRC" "$dest"
}

copy_regular "$HOME/.claude/pstack-models.md"
copy_regular "$HOME/.gemini/config/pstack-models.md"
copy_regular "$HOME/.codex/pstack-models.md"

CODEX_AGENTS="$HOME/.codex/AGENTS.md"
if [[ ! -f "$CODEX_AGENTS" ]]; then
  echo "Missing Codex AGENTS.md: $CODEX_AGENTS" >&2
  exit 1
fi

python3 - "$SRC" "$CODEX_AGENTS" <<'PY'
from pathlib import Path
import sys

src_path = Path(sys.argv[1])
agents_path = Path(sys.argv[2])

start_marker = "<!-- pstack model configuration -->"
end_marker = "<!-- end pstack model configuration -->"

agents_text = agents_path.read_text(encoding="utf-8")
start_idx = agents_text.find(start_marker)
end_idx = agents_text.find(end_marker)

if start_idx == -1 or end_idx == -1 or end_idx < start_idx:
    sys.exit(f"Could not find pstack markers in {agents_path}")

src_lines = [
    line
    for line in src_path.read_text(encoding="utf-8").splitlines()
    if not line.startswith("session hook:")
]
block = (
    f"{start_marker}\n"
    + "\n".join(src_lines).rstrip()
    + f"\n{end_marker}"
)

updated = (
    agents_text[:start_idx]
    + block
    + agents_text[end_idx + len(end_marker):]
)

tmp_path = agents_path.with_suffix(".md.tmp")
tmp_path.write_text(updated, encoding="utf-8")
tmp_path.replace(agents_path)
PY

echo "Synced $SRC to:"
echo "  - $HOME/.claude/pstack-models.md"
echo "  - $HOME/.gemini/config/pstack-models.md"
echo "  - $HOME/.codex/pstack-models.md"
echo "  - $CODEX_AGENTS (pstack block)"
