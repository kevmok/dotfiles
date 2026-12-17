#!/usr/bin/env bash
set -euo pipefail

# Bootstrap pstack plugins/marketplaces across Claude Code, Codex, and OpenCode.

GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m'

info() { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }

has_cmd() {
  command -v "$1" >/dev/null 2>&1
}

# 1. Claude Code: pstack@cursor-plugins
if has_cmd claude; then
  if claude plugin list 2>/dev/null | grep -q "pstack@cursor-plugins"; then
    info "Claude Code plugin pstack@cursor-plugins already installed"
  else
    info "Adding cursor/plugins marketplace and installing pstack@cursor-plugins"
    claude plugin marketplace add cursor/plugins || warn "Could not add cursor/plugins marketplace (may already exist)"
    claude plugin install pstack@cursor-plugins || warn "Could not install pstack@cursor-plugins; run inside claude: /plugin install pstack@cursor-plugins"
  fi
else
  warn "claude CLI not found; skipping Claude Code pstack plugin install"
fi

# 2. Codex: pstack@pstack-claude
if has_cmd codex; then
  if codex plugin --help >/dev/null 2>&1; then
    info "Ensuring Codex pstack-claude marketplace and plugin"
    codex plugin marketplace add https://github.com/michael-denyer/pstack-claude.git >/dev/null 2>&1 || true
    codex plugin add pstack@pstack-claude >/dev/null 2>&1 || warn "Codex pstack@pstack-claude may already be installed or require interactive /plugins setup"
  else
    warn "Installed codex CLI does not expose 'codex plugin'; pstack-claude marketplace is configured in ~/.codex/config.toml"
  fi
else
  warn "codex CLI not found; pstack-claude marketplace is configured in ~/.codex/config.toml"
fi

# 3. OpenCode: michael-denyer/pstack-claude skills
PSTACK_CLAUDE_DIR="$HOME/code/github/michael-denyer/pstack-claude"
if [[ -d "$PSTACK_CLAUDE_DIR/.git" ]]; then
  info "Updating $PSTACK_CLAUDE_DIR"
  git -C "$PSTACK_CLAUDE_DIR" pull --ff-only >/dev/null 2>&1 || warn "Could not fast-forward $PSTACK_CLAUDE_DIR"
else
  info "Cloning michael-denyer/pstack-claude for OpenCode skills"
  mkdir -p "$(dirname "$PSTACK_CLAUDE_DIR")"
  git clone https://github.com/michael-denyer/pstack-claude.git "$PSTACK_CLAUDE_DIR"
fi

if [[ -d "$PSTACK_CLAUDE_DIR/plugins/pstack/skills" ]]; then
  mkdir -p "$HOME/.config/opencode/skills"
  for skill_dir in "$PSTACK_CLAUDE_DIR/plugins/pstack/skills"/*/; do
    [[ -d "$skill_dir" ]] || continue
    skill_name="$(basename "$skill_dir")"
    target="$HOME/.config/opencode/skills/$skill_name"
    if [[ ! -e "$target" && ! -L "$target" ]]; then
      ln -s "$skill_dir" "$target"
    fi
  done
  info "Linked pstack skills into ~/.config/opencode/skills"
fi

# 4. Sync canonical pstack model overrides across harnesses
if [[ -x "$HOME/.agents/sync-pstack-models.sh" && -f "$HOME/.codex/AGENTS.md" ]]; then
  "$HOME/.agents/sync-pstack-models.sh"
fi
