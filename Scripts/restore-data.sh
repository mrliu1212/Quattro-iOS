#!/bin/sh
# Xcode passes its resource folder. CLI tests use the untracked local copies.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
dest=${1:-"$root/Quattro"}
mkdir -p "$dest"
cd "$dest"
for db in Atlas.sqlite Lexicon.sqlite Verbs.sqlite; do
    /usr/bin/gzip -dc "$root/Data/$db.gz" > "$db"
done
/usr/bin/shasum -a 256 -c "$root/Data/SHA256SUMS"
