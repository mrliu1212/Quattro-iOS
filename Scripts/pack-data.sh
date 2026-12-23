#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
work=$(mktemp -d .build/data.XXXXXX)
for name in Atlas Lexicon Verbs; do
    db="$name.sqlite"
    test -s "Quattro/$db" || { echo "Missing Quattro/$db" >&2; exit 1; }
    test "$(sqlite3 -readonly "Quattro/$db" 'PRAGMA quick_check')" = ok || exit 1
    gzip -n -9 -c "Quattro/$db" > "$work/$db.gz"
    gzip -dc "$work/$db.gz" | cmp - "Quattro/$db"
    (cd Quattro && shasum -a 256 "$db") >> "$work/SHA256SUMS"
done
mv "$work"/*.gz "$work/SHA256SUMS" Data/
rmdir "$work"
