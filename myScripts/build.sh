#!/usr/bin/env bash
# Builds the Chromium review copy of Crest from this checkout with the
# prebuilt engine crest-browser/Crest publishes, then prints how to start it.
#
# Environment overrides:
#   CREST_SIGNING_IDENTITY  codesign identity (default: the first valid "Apple Development" one)
#   CREST_REVIEW_APP        output app (default: ~/Applications/Crest Chromium Review.app)
#   CREST_REVIEW_PROFILE    profile folder (default: ~/Library/Application Support/Crest Chromium Review)
#   CREST_REVIEW_DERIVED_DATA  Xcode build folder (default: ~/Library/Developer/Xcode/DerivedData/Crest-ChromiumReview)
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
app="${CREST_REVIEW_APP:-$HOME/Applications/Crest Chromium Review.app}"
profile="${CREST_REVIEW_PROFILE:-$HOME/Library/Application Support/Crest Chromium Review}"
engine_cache="$HOME/Library/Caches/Crest-local-release"
upstream="https://github.com/crest-browser/Crest/releases/download"
# Outside the checkout: bootstrap refuses to run while build output is inside it.
derived="${CREST_REVIEW_DERIVED_DATA:-$HOME/Library/Developer/Xcode/DerivedData/Crest-ChromiumReview}"
core_dir="$repo/CrestCore/artifacts/mac-core"
lsregister="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

step() { printf '\n==> %s\n' "$*"; }
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }

cd "$repo"

step "Checking the signing identity"
identity="${CREST_SIGNING_IDENTITY:-}"
if [[ -z "$identity" ]]; then
  identity="$(security find-identity -v -p codesigning | awk '/"Apple Development: / { print $2; exit }')"
fi
[[ -n "$identity" ]] || fail "No valid Apple Development identity. Create one in Xcode > Settings > Accounts, and make sure Apple's WWDR G3 certificate is installed."
echo "Signing with $identity"

step "Generating sources and the Xcode project"
mise run bootstrap

step "Resolving the Chromium engine"
tag="$(mise run --quiet engine:key tag)"
asset="$(mise run --quiet engine:key asset)"
engine="$engine_cache/$tag/Chromium.app"
if [[ -d "$engine" ]]; then
  echo "Using cached $tag"
else
  echo "Downloading $tag from crest-browser/Crest"
  download="$(mktemp -d "${TMPDIR%/}/crest-engine.XXXXXX")"
  trap 'rm -rf "$download"' EXIT
  if ! curl -fL --retry 3 -o "$download/$asset" "$upstream/$tag/$asset" \
    || ! curl -fsSL --retry 3 -o "$download/$asset.sha256" "$upstream/$tag/$asset.sha256"; then
    fail "Upstream publishes no engine for $tag. This checkout changed a Chromium engine input; see the fork section in AGENTS.md."
  fi
  (cd "$download" && shasum -a 256 -c "$asset.sha256")
  ditto -x -k "$download/$asset" "$download/extracted"
  [[ -d "$download/extracted/Chromium.app" ]] || fail "The engine archive holds no Chromium.app"
  mkdir -p "$engine_cache"
  # Keep only the engine this checkout needs.
  find "$engine_cache" -mindepth 1 -maxdepth 1 -name 'chromium-engine-*' -exec rm -rf {} +
  mv "$download/extracted" "$engine_cache/$tag"
fi

step "Building the native core"
mise run package:mac-core

step "Building the CrestChromiumUI framework"
xcodebuild build -quiet \
  -project Crest.xcodeproj \
  -scheme CrestChromiumUI \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath "$derived" \
  CREST_CORE_LIBRARY_DIR="$core_dir" \
  CODE_SIGNING_ALLOWED=NO

step "Removing the previous build"
pkill -f "$app/Contents/MacOS/" 2>/dev/null || true
for _ in $(seq 1 50); do
  pgrep -f "$app/Contents/MacOS/" >/dev/null || break
  sleep 0.2
done
pgrep -f "$app/Contents/MacOS/" >/dev/null && fail "The running review app did not quit"
if [[ -e "$app" ]]; then
  "$lsregister" -u "$app" 2>/dev/null || true
  rm -rf "$app"
fi

step "Packaging the app"
mkdir -p "$(dirname "$app")"
mise run package:chromium-host \
  --browser "$engine" \
  --ui "$derived/Build/Products/Release/CrestChromiumUI.framework" \
  --core "$core_dir/CrestCore.Native.dylib" \
  --signing-identity "$identity" \
  --output "$app"
codesign --verify --deep --strict "$app"
mkdir -p "$profile"

step "Done"
echo "Built $app"
echo "Start it with:"
printf '  open -n "%s" --args --crest-control-plane --user-data-dir="%s"\n' "$app" "$profile"
