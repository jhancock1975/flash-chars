#!/bin/bash
# Build and run the unit tests (and, with --ui, the UI tests) on a simulator.
#
#   scripts/test.sh            # unit tests
#   scripts/test.sh --ui       # unit + UI tests
#   TEST_DESTINATION='platform=iOS Simulator,name=iPhone 17 Pro' scripts/test.sh
#   TEST_DESTINATION='platform=macOS' scripts/test.sh   # unit tests on the Mac (do not add --ui: it drives the mouse)
#
# Read the exit status, not the tail of the log.
set -uo pipefail
cd "$(dirname "$0")/.."
DEST=${TEST_DESTINATION:-'platform=iOS Simulator,name=iPhone 17'}
LOG=${TEST_LOG:-${TMPDIR:-/tmp}/flashchars-tests.log}
ONLY=(-only-testing:FlashCharsTests)
[[ "${1:-}" == "--ui" ]] && ONLY=()

command -v xcodegen >/dev/null && xcodegen generate --quiet
xcodebuild test -project FlashChars.xcodeproj -scheme FlashChars -destination "$DEST" \
    ${ONLY[@]+"${ONLY[@]}"} > "$LOG" 2>&1
status=$?
grep -E "^(✔|✘|Test Case .*(passed|failed)|.*error:|\*\* TEST)" "$LOG" | grep -vE "^✔ Test [^r]" | tail -40
grep -cE "^✔ Test .* passed|Test Case .* passed" "$LOG" | sed 's/^/passed: /'
echo "log: $LOG  exit: $status"
exit $status
