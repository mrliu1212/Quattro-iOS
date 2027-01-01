#!/bin/bash
# Test the files that ship in a clean checkout, preserving locally rebuilt data.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
python3 -B Tests/check_showcase.py
work=$root/.build/checks
mkdir -p "$work/Quattro"
cp Quattro/Frequency.db Quattro/*.txt Quattro/Interface.json "$work/Quattro/"
/bin/sh Scripts/restore-data.sh "$work/Quattro"
run_check() {
    local group=$1
    shift
    echo "Running ${group} checks"
    xcrun swiftc -module-cache-path "$work/modules" Quattro/Dictionary/Lexicon.swift Quattro/Dictionary/CardBatch.swift \
        Quattro/Verbs/VerbData.swift "$@" "Tests/${group}Checks.swift" -o "$work/$group"
    (cd "$work" && "./$group")
}
run_check Lookup
run_check Verb
run_check Journal Quattro/Journal/Journal.swift
run_check Offline
run_check Daily Quattro/Daily/Lesson.swift Quattro/App/Localization.swift
run_check Interest Quattro/Daily/{Lesson,Interests,NewsFeed}.swift Quattro/App/Localization.swift
run_check Practice Quattro/Journal/Journal.swift Quattro/Practice/Practice.swift
run_check Chat Quattro/Journal/Journal.swift Quattro/Practice/{Practice,ChatModel,ChatAPI}.swift
python3 -B Tests/check_verbs.py "$work/Quattro/Verbs.sqlite"
