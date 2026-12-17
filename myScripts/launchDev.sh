#!/usr/bin/env bash
# Launches the Chromium review copy of Crest that build.sh made, with its own
# profile folder. Takes the same CREST_REVIEW_APP and CREST_REVIEW_PROFILE
# overrides as build.sh.
set -euo pipefail

scripts="$(cd "$(dirname "$0")" && pwd)"
app="${CREST_REVIEW_APP:-$HOME/Applications/Crest Chromium Review.app}"
profile="${CREST_REVIEW_PROFILE:-$HOME/Library/Application Support/Crest Chromium Review}"

if [[ ! -d "$app" ]]; then
  printf 'No dev build at %s\nBuild it first with %s/buildDev.sh\n' "$app" "$scripts" >&2
  exit 1
fi

# A second copy on the same profile would fight over it: bring the running one forward instead.
if pgrep -f "$app/Contents/MacOS/" >/dev/null; then
  printf 'Crest dev is already running; bringing it to the front.\n'
  open "$app"
  exit 0
fi

mkdir -p "$profile"
printf 'Launching %s\n' "$app"
open -n "$app" --args --crest-control-plane --user-data-dir="$profile"
