#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "$0")" && pwd)"
BREWFILE="$DOTFILES_DIR/Brewfile"

# Ensure common user tool dirs are on PATH during bootstrap
export PATH="$HOME/.local/bin:$HOME/.bun/bin:$HOME/.opencode/bin:/opt/homebrew/bin:$PATH"

GREEN='\033[0;32m'
YELLOW='\033[0;33m'
RED='\033[0;31m'
NC='\033[0m'

info() { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[x]${NC} $1"; }

usage() {
    cat <<'EOF'
Usage: ./setup-dev-env.sh [step]

Steps:
  prereqs   Install or verify Xcode Command Line Tools and Homebrew
  packages  Install or update baseline Homebrew packages from Brewfile
  dotfiles  Run dotfiles symlink/template bootstrap
  post      Install Antidote, uv, Bun, Node 22/mise, OpenCode, browse, pstack, and locked skills
  pstack    Bootstrap pstack plugins/marketplaces (Claude, Codex, OpenCode) and sync models
  skills    Reinstall locked agent skills from agents/.skill-lock.json

Examples:
  ./setup-dev-env.sh           # run all steps in order
  ./setup-dev-env.sh packages  # rerun only package installation
  ./setup-dev-env.sh dotfiles  # rerun only dotfiles install
  ./setup-dev-env.sh pstack    # rerun only pstack plugin bootstrap
  ./setup-dev-env.sh skills    # rerun only locked skills install
EOF
}

has_cmd() {
    command -v "$1" >/dev/null 2>&1
}

ensure_xcode_clt() {
    if xcode-select -p >/dev/null 2>&1; then
        info "Xcode Command Line Tools already installed"
        return 0
    fi

    warn "Xcode Command Line Tools not found"
    warn "Run: xcode-select --install"
    return 1
}

ensure_homebrew() {
    if has_cmd brew; then
        info "Homebrew already installed"
        return 0
    fi

    warn "Homebrew not found"
    warn "Install it with: /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
    return 1
}

run_prereqs() {
    info "Step 1/4: verifying developer prerequisites"
    local ok=0
    ensure_xcode_clt || ok=1
    ensure_homebrew || ok=1

    if [[ $ok -ne 0 ]]; then
        error "Install missing prerequisites, then rerun ./setup-dev-env.sh prereqs"
        exit 1
    fi
}

run_packages() {
    info "Step 2/4: installing baseline Homebrew packages"

    if ! has_cmd brew; then
        error "Homebrew is required before running the packages step"
        exit 1
    fi

    if [[ ! -f "$BREWFILE" ]]; then
        error "Brewfile not found at $BREWFILE"
        exit 1
    fi

    brew update
    brew bundle --file "$BREWFILE"
}

run_dotfiles() {
    info "Step 3/4: linking dotfiles"
    "$DOTFILES_DIR/install.sh"
}

install_antidote_if_missing() {
    if [[ -d "$HOME/.antidote" ]]; then
        info "Antidote already installed at ~/.antidote"
        return 0
    fi

    info "Installing Antidote plugin manager"
    git clone --depth=1 https://github.com/mattmc3/antidote.git "$HOME/.antidote"
}

install_uv_if_missing() {
    if has_cmd uv; then
        info "uv already installed"
        return 0
    fi

    info "Installing uv"
    curl -LsSf https://astral.sh/uv/install.sh | sh
}

install_bun_if_missing() {
    if has_cmd bun; then
        info "Bun already installed"
        return 0
    fi

    info "Installing Bun"
    curl -fsSL https://bun.sh/install | bash
}

install_node_and_mise_tools() {
    if ! has_cmd mise; then
        warn "mise not found; skipping Node 22 / mise tool setup (run ./setup-dev-env.sh packages first)"
        return 0
    fi

    if has_cmd node && node -v 2>/dev/null | grep -qE '^v22\.'; then
        info "Node 22 already available ($(node -v))"
    else
        info "Installing Node 22 via mise"
        mise use --global node@22
    fi

    if [[ -f "$HOME/.config/mise/config.toml" ]]; then
        info "Ensuring configured mise tools are installed"
        mise install -y
    fi
}

install_opencode_if_missing() {
    if has_cmd opencode; then
        info "OpenCode already installed"
        return 0
    fi

    info "Installing OpenCode"
    curl -fsSL https://opencode.ai/install | bash
}

install_browse_if_missing() {
    if has_cmd browse || [[ -x "$HOME/.local/bin/browse" ]]; then
        info "browse already installed"
        return 0
    fi

    info "Installing OpenCode browse native binary"
    curl -fsSL https://opencode.ai/browse/install | bash
}

run_pstack() {
    info "Bootstrapping pstack plugins and model config"
    "$DOTFILES_DIR/agents/bootstrap-pstack.sh"
}

run_skills() {
    info "Reinstalling locked agent skills from agents/.skill-lock.json"
    "$DOTFILES_DIR/agents/install-locked-skills.sh"
}

run_post() {
    info "Step 4/4: installing non-Brew tools, runtimes, pstack, and locked skills"

    install_antidote_if_missing
    install_uv_if_missing
    install_bun_if_missing
    install_node_and_mise_tools
    install_opencode_if_missing
    install_browse_if_missing
    run_pstack
    run_skills

    if [[ -f "$DOTFILES_DIR/secrets.sh" ]]; then
        info "secrets.sh already exists"
    else
        warn "Create and fill secrets: cp \"$DOTFILES_DIR/secrets.example\" \"$DOTFILES_DIR/secrets.sh\" && \$EDITOR \"$DOTFILES_DIR/secrets.sh\""
    fi

    if has_cmd gh; then
        info "Verify GitHub CLI auth with: gh auth status"
    else
        warn "gh is not installed yet; rerun packages after Homebrew is ready"
    fi

    warn "If this is a new Mac, finish local auth/pairing:"
    warn "  1. SSH/GitHub: gh auth login (or add ~/.ssh/id_ed25519 to GitHub)"
    warn "  2. Secrets: fill $DOTFILES_DIR/secrets.sh (ANTHROPIC_API_KEY, etc.)"
    warn "  3. Browse extension: run 'browse install' or 'browse pair' after adding the Chrome extension"
    warn "  4. Reload shell: source ~/.zshrc"
}

run_all() {
    run_prereqs
    run_packages
    run_dotfiles
    run_post
    info "Developer environment setup complete"
}

main() {
    local step="${1:-all}"

    case "$step" in
        all)
            run_all
            ;;
        prereqs)
            run_prereqs
            ;;
        packages)
            run_packages
            ;;
        dotfiles)
            run_dotfiles
            ;;
        post)
            run_post
            ;;
        pstack)
            run_pstack
            ;;
        skills)
            run_skills
            ;;
        -h|--help|help)
            usage
            ;;
        *)
            error "Unknown step: $step"
            usage
            exit 1
            ;;
    esac
}

main "$@"
