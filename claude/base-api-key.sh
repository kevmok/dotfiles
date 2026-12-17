#!/usr/bin/env bash
# apiKeyHelper for the base Claude account: prints ANTHROPIC_API_KEY from dotfiles secrets.
source "$HOME/dotfiles/secrets.sh"
printf '%s' "$ANTHROPIC_API_KEY"
