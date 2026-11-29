#!/bin/sh
# Copies the canonical Alondra1Kit (this repository) into a sibling alondra1-iphone clone, unchanged.
# Usage: scripts/sync-kit.sh [../alondra1-iphone]   Then commit the mirror in alondra1-iphone.
set -eu
cd "$(dirname "$0")/.."
DEST="${1:-../alondra1-iphone}/Alondra1Kit"
rsync -a --delete --exclude .build --exclude .swiftpm --exclude Package.resolved Alondra1Kit/ "$DEST/"
echo "Mirrored Alondra1Kit to $DEST ($(scripts/kit-hash.sh))"
