#!/bin/sh
# Copies the canonical HeyGendaKit (this repository) into a sibling heygenda-ios clone, unchanged.
# Usage: scripts/sync-kit.sh [../heygenda-ios]   Then commit the mirror in heygenda-ios.
set -eu
cd "$(dirname "$0")/.."
DEST="${1:-../heygenda-ios}/HeyGendaKit"
rsync -a --delete --exclude .build --exclude .swiftpm --exclude Package.resolved HeyGendaKit/ "$DEST/"
echo "Mirrored HeyGendaKit to $DEST ($(scripts/kit-hash.sh))"
