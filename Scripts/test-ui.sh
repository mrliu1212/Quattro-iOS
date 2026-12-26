#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
cases=(Chat27 Models25 Chat24 CollapseEnglish APISettings24 History24 Quota24 BasketballBrief CategoryRemoval FolderSave CalendarStream Verb VerbAmbiguity VerbLanguages EnglishVerb)
if (( $# > 0 )); then cases=("$@"); fi
flags=()
for name in "${cases[@]}"; do
    flags+=("-only-testing:QuattroUITests/QuattroUITests/test${name}")
done
xcodebuild -project Quattro.xcodeproj -scheme Quattro \
    -destination "platform=iOS Simulator,name=${SIMULATOR:-iPhone 17}" \
    -derivedDataPath .build/ui -parallel-testing-enabled NO "${flags[@]}" test
