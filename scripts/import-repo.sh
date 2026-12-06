#!/usr/bin/env bash
# Merge another repo into yomichi with its history rewritten into a subfolder.
#   scripts/import-repo.sh <repo url> <subfolder> <branch prefix> <branch to merge>
# All of its branches come along as <prefix>/<branch>; <branch to merge> is merged into the current branch.
set -euo pipefail
src=$1 dir=$2 prefix=$3 merge=$4
Y=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git clone -q "$src" "$tmp/r"
git -C "$tmp/r" for-each-ref --format='%(refname:short)' refs/remotes/origin | grep -v '^origin$\|HEAD' |
  while read -r b; do git -C "$tmp/r" branch -q --track "${b#origin/}" "$b" 2>/dev/null || true; done
git -C "$tmp/r" filter-repo --to-subdirectory-filter "$dir" --force
git -C "$Y" fetch -q "$tmp/r" "refs/heads/*:refs/heads/$prefix/*"
git -C "$Y" merge --allow-unrelated-histories --no-edit -m "Import $(basename "$src" .git) into $dir (history kept)" "$prefix/$merge"
git -C "$Y" branch --list "$prefix/*"
