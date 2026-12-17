# Load ~/.local/bin/env when present (uv / local binaries)
[ -f "$HOME/.local/bin/env" ] && . "$HOME/.local/bin/env"

# Ensure ~/.local/bin is on PATH (browse, node, uv, claude, claude-account)
export PATH="$HOME/.local/bin:$PATH"
