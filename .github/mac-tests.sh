#!/bin/bash
# The iOS CI checks (content, unit tests, UI tests with screenshots) on the owner's Mac mini.
# Runs when a commit is pushed to a mac-test/* branch. Results are public: never put secrets here.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
mkdir -p "$RESULTS_DIR/screenshots"
RC=0
{ git rev-parse HEAD; xcodebuild -version; sw_vers; } | tee "$RESULTS_DIR/BUILD-INFO.txt"
if command -v node >/dev/null; then node tools/validate-content.mjs || RC=1; else echo "no node here: content is checked on GitHub"; fi
cd app && xcodegen generate || exit 1
export TEST_RUNNER_SCREENSHOT_DIR="$RESULTS_DIR/screenshots" TEST_RUNNER_STORE_SHOTS=0
run() { # test target
  xcodebuild test -project GeoSports.xcodeproj -scheme GeoSports -configuration Debug -destination "id=$SIMULATOR_ID" \
    -derivedDataPath "$DERIVED_DATA" -clonedSourcePackagesDirPath "$PACKAGES_DIR" -only-testing:"$1" \
    -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO > "$RESULTS_DIR/$1.log" 2>&1
  grep -E "error:|Test Case .* (failed|passed)|Executed [0-9]+ tests|[*][*] (TEST|BUILD)" "$RESULTS_DIR/$1.log" | sort -u | head -150
  grep -qF "** TEST SUCCEEDED **" "$RESULTS_DIR/$1.log" || RC=1
}
run GeoSportsTests
run GeoSportsUITests
exit $RC
