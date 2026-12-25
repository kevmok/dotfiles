#!/usr/bin/env bash
# Antigravity keeps only its 500 newest conversations and deletes the rest at startup, with no
# setting to change that (google-antigravity/antigravity-cli#1417). This copies every
# conversation to ~/.local/share/agent-history/antigravity and never deletes from there.
set -euo pipefail

dest="$HOME/.local/share/agent-history/antigravity"

archive() {
    local store="$1" out="$dest/$2" db copy
    mkdir -p "$out/conversations"

    for db in "$store"/conversations/*.db; do
        [[ -f "$db" ]] || continue
        copy="$out/conversations/$(basename "$db")"
        # New messages land in the -wal file first, so check both.
        [[ ! -e "$copy" || "$db" -nt "$copy" || "$db-wal" -nt "$copy" ]] || continue
        # .backup reads a live database safely and folds the -wal in.
        if /usr/bin/sqlite3 -cmd ".timeout 5000" "$db" ".backup '$copy.tmp'"; then
            mv "$copy.tmp" "$copy"
        else
            rm -f "$copy.tmp"
            echo "$(date '+%F %T') could not copy $db" >&2
        fi
    done

    # Attachments, plans and other files each conversation wrote.
    [[ ! -d "$store/brain" ]] || rsync -a "$store/brain" "$out/"
}

archive "$HOME/.gemini/antigravity-cli" cli
[[ ! -d "$HOME/.gemini/antigravity" ]] || archive "$HOME/.gemini/antigravity" app

for store in "$HOME"/.t3/userdata/providers/antigravity/*/antigravity-acp; do
    [[ -d "$store" ]] || continue
    archive "$store" "t3-$(basename "$(dirname "$store")" | cut -c1-12)"
done
