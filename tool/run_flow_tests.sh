#!/bin/bash
# Runs integration_test/flows_test.dart on a running Android emulator, against
# local Firebase emulators and the rules in firestore.rules.
#   tool/run_flow_tests.sh emulator-5554 [folder for screenshots]
set -euo pipefail
cd "$(dirname "$0")/.."
APK=build/app/outputs/flutter-apk/app-debug.apk

if [ "${1:-}" = --drive ]; then # called back by emulators:exec, below
  node tool/seed_flow_tests.mjs
  LOG=$(mktemp)
  flutter drive -d "$DEVICE" --use-application-binary "$APK" \
      --driver test_driver/store_screenshots.dart \
      --target integration_test/flows_test.dart 2>&1 | tee "$LOG" |
    while IFS= read -r line; do
      echo "$line"
      case "$line" in *FLOW_SHOT*)
        if [ -n "$SHOTS" ]; then
          sleep 0.7
          adb -s "$DEVICE" exec-out screencap -p > "$SHOTS/${line##* }.png" < /dev/null
        fi ;;
      esac
    done
  # A main() that throws registers no tests, and none failing reads as a pass.
  # Four tests, plus setUpAll and tearDownAll.
  grep -q '+6: All tests passed' "$LOG"
  exit
fi

export DEVICE=${1:?give an emulator id, e.g. emulator-5554}
export SHOTS=${2:-}
case "$DEVICE" in emulator-*) ;; *) echo "emulators only" >&2; exit 1 ;; esac
flutter build apk --debug --target integration_test/flows_test.dart
# Airplane mode: nothing can reach production. The two local emulators come in
# over adb instead of the network.
adb -s "$DEVICE" shell cmd connectivity airplane-mode enable
adb -s "$DEVICE" reverse tcp:8080 tcp:8080
adb -s "$DEVICE" reverse tcp:9099 tcp:9099
adb -s "$DEVICE" install -r -g "$APK"
CONFIG=$(mktemp -d)
cp firestore.rules firestore.indexes.json "$CONFIG"
cat > "$CONFIG/firebase.json" <<'J'
{"firestore":{"rules":"firestore.rules","indexes":"firestore.indexes.json"},
 "emulators":{"auth":{"port":9099},"firestore":{"port":8080},"ui":{"enabled":false}}}
J
firebase emulators:exec --config "$CONFIG/firebase.json" --only auth,firestore \
  --project bhajan-sangraha-pahadilabs "'$PWD/tool/run_flow_tests.sh' --drive"
