#!/bin/bash
# Copies local-agent-factory into the git repo you are in. Its agents and skills
# only work inside a project, so they are not linked for every project like the
# others. Never overwrites a file: ones that are already there are listed.

set -euo pipefail

KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/local-agent-factory"

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

[ -e "$KIT/README.md" ] || die "$KIT is empty. Run ./install.sh in the dotfiles repo"
PROJECT="$(git rev-parse --show-toplevel 2>/dev/null)" || die "run this inside a git repo"

copied=0
kept=()
while IFS= read -r -d '' file; do
  case "$file" in
    README.md | LICENSE | .gitignore) continue ;;
  esac
  if [ -e "$PROJECT/$file" ] || [ -L "$PROJECT/$file" ]; then
    cmp -s "$KIT/$file" "$PROJECT/$file" || kept+=("$file")
    continue
  fi
  mkdir -p "$PROJECT/$(dirname "$file")"
  cp -p "$KIT/$file" "$PROJECT/$file"
  copied=$((copied + 1))
done < <(git -C "$KIT" ls-files -z)

printf 'Copied %s files into %s\n' "$copied" "$PROJECT"
if [ "${#kept[@]}" -gt 0 ]; then
  printf 'Kept yours, so merge these by hand from %s:\n' "$KIT"
  printf '  %s\n' "${kept[@]}"
fi
printf 'Now follow the Install section of %s/README.md\n' "$KIT"
