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
run() { # log name, simulator, what to test, extra xcodebuild arguments
  local log="$RESULTS_DIR/$1.log" sim="$2" only="$3"; shift 3
  xcodebuild test -project GeoSports.xcodeproj -scheme GeoSports -configuration Debug -destination "id=$sim" \
    -derivedDataPath "$DERIVED_DATA" -clonedSourcePackagesDirPath "$PACKAGES_DIR" -only-testing:"$only" \
    -parallel-testing-enabled NO "$@" CODE_SIGNING_ALLOWED=NO > "$log" 2>&1
  grep -E "error:|Test Case .* (failed|passed)|Executed [0-9]+ tests|REMINDER-CALENDAR|[*][*] (TEST|BUILD)" "$log" | sort -u | head -150
  grep -qF "** TEST SUCCEEDED **" "$log" || RC=1
}
run GeoSportsTests "$SIMULATOR_ID" GeoSportsTests
# a phone set to Thailand (Buddhist calendar): dated reminders must still fire
run GeoSportsTests-TH "$SIMULATOR_ID" GeoSportsTests/RemindersTests -testLanguage th -testRegion TH
run GeoSportsUITests "$SIMULATOR_ID" GeoSportsUITests
# the same screens on the smallest and the largest iPhone, on simulators made and deleted here
screens() { # folder, device names in order of preference
  local dir="$1" id="" name; shift
  for name in "$@"; do id=$(xcrun simctl create "geosports-$dir" "$name" 2>/dev/null) && break; done
  if [ -z "$id" ]; then echo "no simulator for $dir"; RC=1; return; fi
  echo "$dir: $name"
  export TEST_RUNNER_SCREENSHOT_DIR="$RESULTS_DIR/screenshots-$dir"; mkdir -p "$TEST_RUNNER_SCREENSHOT_DIR"
  run "Screens-$dir" "$id" GeoSportsUITests/ScreensUITests
  xcrun simctl shutdown "$id" 2>/dev/null; xcrun simctl delete "$id"
}
screens small "iPhone SE (3rd generation)" "iPhone 13 mini" "iPhone 17e" "iPhone 16e"
screens large "iPhone 17 Pro Max" "iPhone 16 Pro Max"
exit $RC
