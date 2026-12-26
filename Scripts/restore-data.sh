#!/bin/sh
# Xcode passes its resource folder. CLI tests use the untracked local copies.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
dest=${1:-"$root/Quattro"}
mkdir -p "$dest"
cd "$dest"
# Keep the supplemental dictionary in three uploadable segments.
cat "$root/Data/Atlas.sqlite.gz.a" "$root/Data/Atlas.sqlite.gz.b" "$root/Data/Atlas.sqlite.gz.c" \
    | /usr/bin/gzip -dc > Atlas.sqlite
for db in Lexicon.sqlite Verbs.sqlite Labels.sqlite; do
    /usr/bin/gzip -dc "$root/Data/$db.gz" > "$db"
done
/usr/bin/shasum -a 256 -c "$root/Data/SHA256SUMS"
