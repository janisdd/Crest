#!/usr/bin/env bash
# Fetches the latest changes from the original repository (crest-browser/Crest)
# and merges them into one of this fork's branches, main by default. Adds the
# upstream remote the first time. Stops on a merge conflict and leaves it for
# you to resolve; pushes nothing.
#
# Usage: syncUpstream.sh [branch]   (default: main)
#
# Environment overrides:
#   CREST_UPSTREAM_URL     upstream repository (default: https://github.com/crest-browser/Crest.git)
#   CREST_UPSTREAM_BRANCH  upstream branch to merge (default: main)
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
target="${1:-main}"
upstream_url="${CREST_UPSTREAM_URL:-https://github.com/crest-browser/Crest.git}"
upstream_branch="${CREST_UPSTREAM_BRANCH:-main}"
# The fork reuses the engine upstream publishes; changes here mean a new one.
engine_inputs=(
  CrestEngines/Chromium/source.lock.json
  CrestEngines/Chromium/host-inputs.json
  CrestEngines/Chromium/Patches
  CrestEngines/Chromium/Overlay
  CrestEngines/Chromium/Apple/CrestChromiumHost.h
  CrestEngines/Chromium/Hosts
  CrestEngines/Chromium/Layers
  CrestContracts/include
  CrestCore/native/ContentFilter/include/crest_content_filter.h
  .config/mise/tasks/engine
  .config/mise/lib/chromium_host.py
)

cd "$repo"

if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
  printf 'You have uncommitted changes. Commit or stash them first.\n' >&2
  exit 1
fi
if ! git show-ref --verify --quiet "refs/heads/$target"; then
  printf 'No local branch named %s.\n' "$target" >&2
  exit 1
fi

if ! git remote get-url upstream >/dev/null 2>&1; then
  printf '==> Adding remote upstream: %s\n' "$upstream_url"
  git remote add upstream "$upstream_url"
fi

printf '==> Fetching upstream\n'
git fetch --quiet upstream

incoming="upstream/$upstream_branch"
read -r behind ahead < <(git rev-list --left-right --count "$incoming...$target")
if [[ "$behind" -eq 0 ]]; then
  printf '%s already has everything from %s.\n' "$target" "$incoming"
  exit 0
fi
printf '%s is %s commit(s) behind %s and %s ahead.\n' "$target" "$behind" "$incoming" "$ahead"

start="$(git symbolic-ref --quiet --short HEAD || git rev-parse HEAD)"
before="$(git rev-parse "$target")"
if [[ "$start" != "$target" ]]; then
  git switch --quiet "$target"
fi

printf '==> Merging %s into %s\n' "$incoming" "$target"
if ! git merge --no-edit --no-stat "$incoming"; then
  printf '\nThe merge stopped on conflicts in:\n' >&2
  git diff --name-only --diff-filter=U | sed 's/^/  /' >&2
  printf '\nYou are on %s. Resolve them, then "git add" the files and "git commit",\n' "$target" >&2
  printf 'or undo the merge with "git merge --abort".\n' >&2
  exit 1
fi

changed_engine="$(git diff --stat "$before" HEAD -- "${engine_inputs[@]}")"
if [[ -n "$changed_engine" ]]; then
  printf '\nNote: upstream changed Chromium engine inputs. Keep them as upstream has them,\n'
  printf 'so the build finds the engine upstream published:\n%s\n' "$changed_engine"
fi

if [[ "$start" != "$target" ]]; then
  git switch --quiet "$start"
fi

printf '\nMerged. Nothing was pushed; to publish it run: git push origin %s\n' "$target"
