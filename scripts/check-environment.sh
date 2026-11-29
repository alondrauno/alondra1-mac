#!/bin/sh
# DEV-only guard (like Android OPS-ENV-01): the app bundle must not contain production endpoints or keys.
# Usage: scripts/check-environment.sh "build/Alondra1 Dev.app"
set -eu
APP="$1"
if grep -rIl -E 'config2?\.alondra1\.com|(^|[^.a-z0-9-])api\.alondra1\.com|-api\.alondra1\.com' "$APP" >/dev/null 2>&1 || \
   strings -a "$APP/Contents/MacOS/Alondra1Mac" | grep -E 'config2?\.alondra1\.com|https://([a-z0-9-]+-)?api\.alondra1\.com' >/dev/null; then
  echo "Production endpoint found in a DEV build" >&2; exit 1
fi
strings -a "$APP/Contents/MacOS/Alondra1Mac" | grep -q 'config.alondra1.dev' || { echo "Dev discovery source missing" >&2; exit 1; }
echo "Environment check passed: dev only"
