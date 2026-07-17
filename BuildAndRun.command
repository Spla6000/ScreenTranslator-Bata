#!/bin/bash
# Double-click me in Finder: quits any running copy, rebuilds, and launches the app.
cd "$(dirname "$0")"
pkill -x ScreenTranslator 2>/dev/null && sleep 1
mkdir -p build
./build.sh 2>&1 | tee build/last-build.log
STATUS=${PIPESTATUS[0]}
if [ "$STATUS" -eq 0 ]; then
  open build/ScreenTranslator.app
  echo ""
  echo "=== BUILD OK — app launched ==="
else
  echo ""
  echo "=== BUILD FAILED (exit $STATUS) — see messages above ==="
fi
