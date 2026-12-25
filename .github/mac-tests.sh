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
# signed for the simulator only (no certificate): an unsigned app gets no notifications and no test purchases there
SIGN=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual CODE_SIGNING_ALLOWED=YES CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM=)
run() { # log name, simulator, what to test, extra xcodebuild arguments
  local log="$RESULTS_DIR/$1.log" sim="$2" only="$3"; shift 3
  xcodebuild test -project GeoSports.xcodeproj -scheme GeoSports -configuration Debug -destination "id=$sim" \
    -derivedDataPath "$DERIVED_DATA" -clonedSourcePackagesDirPath "$PACKAGES_DIR" -only-testing:"$only" \
    -parallel-testing-enabled NO "$@" "${SIGN[@]}" > "$log" 2>&1
  grep -E "error:|Test Case .* (failed|passed|skipped)|Executed [0-9]+ tests|REMINDER-CALENDAR|STORE-CHECK|[*][*] (TEST|BUILD)" "$log" | sort -u | head -150
  grep -qF "** TEST SUCCEEDED **" "$log" || RC=1
}
run GeoSportsTests "$SIMULATOR_ID" GeoSportsTests
# a phone set to Thailand (Buddhist calendar): dated reminders must still fire
run GeoSportsTests-TH "$SIMULATOR_ID" GeoSportsTests/RemindersTests -testLanguage th -testRegion TH
# the same on phones really set to another calendar: a reminder has to arrive there, not only be planned
calendar_phone() { # name, locale
  local id; id=$(xcrun simctl create "geosports-$1" "iPhone 17" 2>/dev/null) || { echo "no simulator for $1"; RC=1; return; }
  xcrun simctl boot "$id"; xcrun simctl bootstatus "$id" >/dev/null
  xcrun simctl spawn "$id" defaults write -g AppleLocale -string "$2"
  xcrun simctl shutdown "$id"; xcrun simctl boot "$id"; xcrun simctl bootstatus "$id" >/dev/null
  sleep 60                                  # a phone that has just started does not know new apps yet
  run "RemindersTests-$1" "$id" GeoSportsTests/RemindersTests
  export TEST_RUNNER_SCREENSHOT_DIR="$RESULTS_DIR/screenshots-$1"
  local before=$RC
  run "Reminder-$1" "$id" GeoSportsUITests/ReminderArrivesUITests
  xcrun simctl spawn "$id" log show --last 9m --style compact --predicate 'subsystem == "com.apple.UserNotifications" AND eventMessage CONTAINS "geosports"' 2>/dev/null | cut -c1-300 | tail -150 > "$RESULTS_DIR/Reminder-$1-system.txt"
  # some simulators refuse every notification of every app; that says nothing about the reminder
  if grep -q "client does not exist" "$RESULTS_DIR/Reminder-$1-system.txt"; then echo "REMINDER-CALENDAR $1: NOT TESTED, this simulator takes no notifications"; RC=$before; fi
  xcrun simctl shutdown "$id" 2>/dev/null; xcrun simctl delete "$id"
}
calendar_phone gregorian "en_LV"
calendar_phone buddhist "th_TH@calendar=buddhist"
calendar_phone japanese "ja_JP@calendar=japanese"
export TEST_RUNNER_SCREENSHOT_DIR="$RESULTS_DIR/screenshots"
run GeoSportsUITests "$SIMULATOR_ID" GeoSportsUITests -skip-testing:GeoSportsUITests/ReminderArrivesUITests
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
