#!/usr/bin/env bash
# Builds the Chromium review copy of Crest with build.sh, then launches it
# with its own profile folder. Takes the same environment overrides.
set -euo pipefail

scripts="$(cd "$(dirname "$0")" && pwd)"
app="${CREST_REVIEW_APP:-$HOME/Applications/Crest Chromium Review.app}"
profile="${CREST_REVIEW_PROFILE:-$HOME/Library/Application Support/Crest Chromium Review}"

"$scripts/build.sh"

printf '\n==> Launching\n'
open -n "$app" --args --crest-control-plane --user-data-dir="$profile"
