#!/bin/bash
# Regenerates every Play Store image.
#   store_assets/build.sh                 capture + compose + verify
#   store_assets/build.sh --compose-only  reuse raw/, e.g. after a caption edit
# Needs: Flutter, Android SDK with the android-37.0 Play image, Node, Python 3 + Pillow.
set -euo pipefail
cd "$(dirname "$0")"
[ -d node_modules/playwright ] || npm install --silent
npx playwright install chromium-headless-shell
if [ "${1:-}" != "--compose-only" ]; then
  python3 fetch_corpus.py   # read-only, public content
  python3 capture.py
fi
node compose.mjs
python3 verify.py
