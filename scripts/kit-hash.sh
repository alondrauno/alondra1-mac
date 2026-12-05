#!/bin/sh
# Content hash of HeyGendaKit (sources, tests, fixtures, resources). The iPhone mirror must report the same value.
set -eu
cd "$(dirname "$0")/../HeyGendaKit"
find . -type f -not -path './.build/*' -not -path './.swiftpm/*' -not -name Package.resolved -not -name .DS_Store | LC_ALL=C sort | while read -r f; do shasum -a 256 "$f"; done | shasum -a 256 | cut -c1-16
