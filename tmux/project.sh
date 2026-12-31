#!/bin/bash
# Pick a project folder in fzf, then open or jump to its tmux session.
# Bound to prefix + f in tmux.conf, and to `proj` in zsh.
# PROJECT_DIRS lists the folders to look in, separated by colons.

set -euo pipefail

session_name() {
  # tmux uses "." and ":" to separate sessions, windows and panes.
  basename "$1" | tr '.: ' '___'
}

list() {
  local root dir roots
  IFS=: read -r -a roots <<< "${PROJECT_DIRS:-$HOME/personal}"
  for root in "${roots[@]}"; do
    for dir in "$root"/*/; do
      [ -d "$dir" ] && printf '%s\n' "${dir%/}"
    done
  done
}

dir="${1:-}"
if [ -z "$dir" ]; then
  # Shows the last two parts of the path, and prints the whole path.
  dir="$(list | awk -F/ '{ print $(NF-1) "/" $NF "\t" $0 }' \
    | fzf --delimiter='\t' --with-nth=1 --prompt='Project> ' --layout=reverse \
    | cut -f2)" || exit 0
fi
[ -n "$dir" ] || exit 0

name="$(session_name "$dir")"
# "=" asks for this exact name. Without it tmux also accepts a prefix.
if ! tmux has-session -t "=$name" 2>/dev/null; then
  tmux new-session -d -s "$name" -c "$dir"
fi

if [ -n "${TMUX:-}" ]; then
  tmux switch-client -t "=$name"
else
  tmux attach-session -t "=$name"
fi
