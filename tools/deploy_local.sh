#!/bin/sh
# macOS counterpart of deploy_local.ps1: mirrors the addon files (isiStatsForever.toc,
# top-level *.lua, LICENSE, media/) into the WoW Forever AddOns folder and removes
# everything else there. Never creates symlinks and never copies .git.
#
# Usage: tools/deploy_local.sh [--dry-run] [target]

set -eu

dry=
if [ "${1:-}" = "--dry-run" ]; then dry=--dry-run; shift; fi
target=${1:-/Applications/World of Warcraft/_forever_/Interface/AddOns/isiStatsForever}
target=${target%/}
repo=$(cd "$(dirname "$0")/.." && pwd -P)

fail() { echo "ERROR: $1" >&2; exit 1; }

# rsync deletes in the target, so refuse anything that is not plainly the addon folder.
[ -f "$repo/isiStatsForever.toc" ] || fail "isiStatsForever.toc not found in $repo"
[ "$(basename "$target")" = isiStatsForever ] || fail "target must end in /isiStatsForever (got $target)"
[ ! -L "$target" ] || fail "target is a symlink: $target"
[ ! -e "$target/.git" ] || fail "target is a git checkout: $target"
[ -d "$(dirname "$target")" ] || fail "AddOns folder not found: $(dirname "$target")"

rsync -rtv $dry --delete --delete-excluded --exclude=.DS_Store \
  --include=/isiStatsForever.toc --include='/*.lua' --include=/LICENSE \
  --include=/media/ --include='/media/**' --exclude='*' \
  "$repo/" "$target/"

if [ -n "$dry" ]; then echo "[dry run] nothing changed"; else echo "[OK] deployed $repo -> $target"; fi
