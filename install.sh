#!/usr/bin/env bash
set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
FORCE_T3=0

for arg in "$@"; do
    case "$arg" in
        --force-t3)
            FORCE_T3=1
            ;;
        -h|--help)
            echo "Usage: ./install.sh [--force-t3]"
            echo "  --force-t3  Overwrite existing ~/.t3/userdata/{client-settings,settings}.json (backed up first)"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m'

info() { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[x]${NC} $1"; }

# Backup existing regular file preserving path relative to $HOME
backup_if_needed() {
    local target="$1"
    if [[ -e "$target" && ! -L "$target" ]]; then
        local rel="${target#"$HOME"/}"
        local backup_path="$BACKUP_DIR/$rel"
        mkdir -p "$(dirname "$backup_path")"
        mv "$target" "$backup_path"
        warn "Backed up $rel to $backup_path"
    elif [[ -L "$target" ]]; then
        rm "$target"
    fi
}

# Create symlink with parent directory creation (idempotent)
link() {
    local src="$1"
    local dest="$2"

    if [[ ! -e "$src" ]]; then
        error "Source not found: $src"
        return 1
    fi

    if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
        info "Already linked $(basename "$src") → $dest"
        return 0
    fi

    mkdir -p "$(dirname "$dest")"
    backup_if_needed "$dest"
    ln -sf "$src" "$dest"
    info "Linked $(basename "$src") → $dest"
}

# Copy mutable config files so app rewrites do not dirty the repo (idempotent)
copy_file() {
    local src="$1"
    local dest="$2"

    if [[ ! -e "$src" ]]; then
        error "Source not found: $src"
        return 1
    fi

    if [[ -f "$dest" && ! -L "$dest" ]] && cmp -s "$src" "$dest"; then
        info "Up to date: $dest"
        return 0
    fi

    mkdir -p "$(dirname "$dest")"
    backup_if_needed "$dest"
    cp "$src" "$dest"
    info "Copied $(basename "$src") → $dest"
}

# Copy only when destination does not exist (or when force=1)
copy_if_missing() {
    local src="$1"
    local dest="$2"
    local force="${3:-0}"

    if [[ -e "$dest" && "$force" -ne 1 ]]; then
        warn "Kept existing $dest (pass --force-t3 to overwrite T3 configs)"
        return 0
    fi

    copy_file "$src" "$dest"
}

# Render a file replacing {{HOME}} with $HOME into dest (idempotent)
render_template() {
    local src="$1"
    local dest="$2"

    if [[ ! -e "$src" ]]; then
        error "Source not found: $src"
        return 1
    fi

    local tmp
    tmp="$(mktemp)"
    python3 - "$src" "$tmp" "$HOME" <<'PY'
from pathlib import Path
import sys
src, dst, home = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
dst.write_text(src.read_text(encoding="utf-8").replace("{{HOME}}", home), encoding="utf-8")
PY

    if [[ -f "$dest" && ! -L "$dest" ]] && cmp -s "$tmp" "$dest"; then
        rm -f "$tmp"
        info "Up to date: $dest"
        return 0
    fi

    mkdir -p "$(dirname "$dest")"
    backup_if_needed "$dest"
    mv "$tmp" "$dest"
    info "Rendered $(basename "$src") → $dest"
}

# Render template only when destination does not exist (or when force=1)
render_template_if_missing() {
    local src="$1"
    local dest="$2"
    local force="${3:-0}"

    if [[ -e "$dest" && "$force" -ne 1 ]]; then
        warn "Kept existing $dest (pass --force-t3 to overwrite T3 configs)"
        return 0
    fi

    render_template "$src" "$dest"
}

echo "╔════════════════════════════════════╗"
echo "║     Dotfiles Installation          ║"
echo "╚════════════════════════════════════╝"
echo ""

# ─────────────────────────────────────────
# Shell
# ─────────────────────────────────────────
info "Setting up shell..."
link "$DOTFILES/zsh/.zshrc" "$HOME/.zshrc"
link "$DOTFILES/zsh/.zprofile" "$HOME/.zprofile"
link "$DOTFILES/zsh/.profile" "$HOME/.profile"

# ─────────────────────────────────────────
# Git
# ─────────────────────────────────────────
info "Setting up git..."
link "$DOTFILES/git/.gitconfig" "$HOME/.gitconfig"
link "$DOTFILES/git/.gitignore_global" "$HOME/.gitignore_global"

# ─────────────────────────────────────────
# Starship prompt
# ─────────────────────────────────────────
info "Setting up starship..."
link "$DOTFILES/starship/starship.toml" "$HOME/.config/starship.toml"

# ─────────────────────────────────────────
# Agents (pstack model config & skill lock)
# ─────────────────────────────────────────
info "Setting up ~/.agents..."
link "$DOTFILES/agents/pstack-models.md" "$HOME/.agents/pstack-models.md"
link "$DOTFILES/agents/sync-pstack-models.sh" "$HOME/.agents/sync-pstack-models.sh"
if [[ ! -e "$HOME/.agents/.skill-lock.json" ]]; then
    copy_file "$DOTFILES/agents/.skill-lock.json" "$HOME/.agents/.skill-lock.json"
else
    info "Kept existing $HOME/.agents/.skill-lock.json"
fi

# ─────────────────────────────────────────
# Claude Code & helper scripts
# ─────────────────────────────────────────
info "Setting up claude..."
mkdir -p "$HOME/.local/bin"
link "$DOTFILES/claude/statusline.sh" "$HOME/.local/bin/claude-statusline"
render_template "$DOTFILES/claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
copy_file "$DOTFILES/claude/settings.json" "$HOME/.claude/settings.json"
render_template "$DOTFILES/claude/base-auth.json" "$HOME/.claude/base-auth.json"
link "$DOTFILES/claude/base-api-key.sh" "$HOME/.claude/base-api-key.sh"
link "$DOTFILES/claude/claude-base" "$HOME/.claude/claude-base"
link "$DOTFILES/claude/claude-account" "$HOME/.config/claude-accounts/bin/claude-account"
link "$HOME/.config/claude-accounts/bin/claude-account" "$HOME/.local/bin/claude-account"

# ─────────────────────────────────────────
# Codex
# ─────────────────────────────────────────
info "Setting up codex..."
copy_file "$DOTFILES/codex/AGENTS.md" "$HOME/.codex/AGENTS.md"
render_template "$DOTFILES/codex/config.toml" "$HOME/.codex/config.toml"
link "$DOTFILES/codex/keybindings.json" "$HOME/.codex/keybindings.json"

# ─────────────────────────────────────────
# Gemini / Antigravity
# ─────────────────────────────────────────
info "Setting up gemini / antigravity..."
link "$DOTFILES/gemini/AGENTS.md" "$HOME/.gemini/config/AGENTS.md"

# Keep every prompt; the default drops all but the newest 2,000. Merged so trusted folders survive.
python3 - "$HOME/.gemini/antigravity-cli/settings.json" <<'PY'
from pathlib import Path
import json, sys
path = Path(sys.argv[1])
settings = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
if settings.get("historySize") != -1:
    settings["historySize"] = -1
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(settings, indent=2) + "\n", encoding="utf-8")
PY

# Archive conversations every hour, because Antigravity deletes all but the newest 500.
if [[ "$(uname)" == "Darwin" ]]; then
    agent="$HOME/Library/LaunchAgents/com.kevmok.archive-antigravity.plist"
    mkdir -p "$HOME/.local/share/agent-history"
    copy_file "$DOTFILES/gemini/archive-antigravity.sh" "$HOME/.local/bin/archive-antigravity"
    render_template "$DOTFILES/gemini/com.kevmok.archive-antigravity.plist" "$agent"
    launchctl bootout "gui/$UID/com.kevmok.archive-antigravity" 2>/dev/null || true
    launchctl bootstrap "gui/$UID" "$agent" || warn "Could not start the Antigravity archive job"
fi

# ─────────────────────────────────────────
# Sync pstack models across harnesses
# ─────────────────────────────────────────
info "Syncing pstack-models.md across harnesses..."
"$HOME/.agents/sync-pstack-models.sh"

# ─────────────────────────────────────────
# OpenCode
# ─────────────────────────────────────────
info "Setting up opencode..."
render_template "$DOTFILES/opencode/opencode.json" "$HOME/.config/opencode/opencode.json"

# OpenCode commands
for cmd in "$DOTFILES/opencode/commands"/*.md; do
    [[ -f "$cmd" ]] && link "$cmd" "$HOME/.config/opencode/command/$(basename "$cmd")"
done

# OpenCode skills
for skill_dir in "$DOTFILES/opencode/skills"/*/; do
    [[ -d "$skill_dir" ]] && link "$skill_dir" "$HOME/.config/opencode/skills/$(basename "$skill_dir")"
done

# OpenCode agents
for agent in "$DOTFILES/opencode/agent"/*.md; do
    [[ -f "$agent" ]] && link "$agent" "$HOME/.config/opencode/agent/$(basename "$agent")"
done

# ─────────────────────────────────────────
# Cursor & Grok Build
# ─────────────────────────────────────────
info "Setting up cursor and grok..."
render_template "$DOTFILES/cursor/mcp.json" "$HOME/.cursor/mcp.json"
copy_file "$DOTFILES/cursor/cli-config.json" "$HOME/.cursor/cli-config.json"
render_template "$DOTFILES/grok/config.toml" "$HOME/.grok/config.toml"

# ─────────────────────────────────────────
# Ghostty terminal
# ─────────────────────────────────────────
info "Setting up ghostty..."
link "$DOTFILES/ghostty/config" "$HOME/.config/ghostty/config"

# ─────────────────────────────────────────
# Atuin (shell history)
# ─────────────────────────────────────────
info "Setting up atuin..."
link "$DOTFILES/atuin/config.toml" "$HOME/.config/atuin/config.toml"

# ─────────────────────────────────────────
# Jujutsu (VCS)
# ─────────────────────────────────────────
info "Setting up jj..."
link "$DOTFILES/jj/config.toml" "$HOME/.config/jj/config.toml"

# ─────────────────────────────────────────
# Zed (editor)
# ─────────────────────────────────────────
info "Setting up zed..."
link "$DOTFILES/zed/settings.json" "$HOME/.config/zed/settings.json"
link "$DOTFILES/zed/keymap.json" "$HOME/.config/zed/keymap.json"

# ─────────────────────────────────────────
# T3 Code (portable configs only — never touches secrets or DBs)
# ─────────────────────────────────────────
info "Setting up T3 Code portable configs..."
copy_file "$DOTFILES/t3/keybindings.json" "$HOME/.t3/userdata/keybindings.json"
copy_if_missing "$DOTFILES/t3/client-settings.json" "$HOME/.t3/userdata/client-settings.json" "$FORCE_T3"
render_template_if_missing "$DOTFILES/t3/settings.json" "$HOME/.t3/userdata/settings.json" "$FORCE_T3"

# ─────────────────────────────────────────
# Secrets
# ─────────────────────────────────────────
if [[ ! -f "$DOTFILES/secrets.sh" ]]; then
    warn "Creating secrets.sh from template..."
    cp "$DOTFILES/secrets.example" "$DOTFILES/secrets.sh"
    warn "Edit $DOTFILES/secrets.sh to add your API keys"
fi

echo ""
echo "════════════════════════════════════════"
info "Done! Reload shell: source ~/.zshrc"
echo "════════════════════════════════════════"
