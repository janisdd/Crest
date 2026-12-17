#!/usr/bin/env bash
# Adds the original repository (crest-browser/Crest) as the "upstream" remote
# and fetches its main branch, the only upstream branch it tracks. Run it once
# after a fresh clone of the fork. Safe to run again: an existing upstream
# remote is pointed at the right address and narrowed to main.
# Pushing to upstream is disabled so a stray "git push upstream" fails.
#
# Environment overrides:
#   CREST_UPSTREAM_URL  upstream repository (default: https://github.com/crest-browser/Crest.git)
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
upstream_url="${CREST_UPSTREAM_URL:-https://github.com/crest-browser/Crest.git}"

cd "$repo"

if current="$(git remote get-url upstream 2>/dev/null)"; then
  if [[ "$current" == "$upstream_url" ]]; then
    printf 'Remote upstream already points at %s\n' "$upstream_url"
  else
    printf '==> Changing remote upstream from %s to %s\n' "$current" "$upstream_url"
    git remote set-url upstream "$upstream_url"
  fi
else
  printf '==> Adding remote upstream: %s\n' "$upstream_url"
  git remote add upstream "$upstream_url"
fi

git remote set-branches upstream main
git remote set-url --push upstream DISABLED

printf '==> Fetching upstream/main\n'
git fetch --prune upstream

printf '\nDone. Remotes:\n'
git remote -v
printf '\nTo merge upstream changes into a branch, run %s/syncUpstream.sh\n' "$(dirname "$0")"
