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
      case "$line" in *FLOW_TAP*) # taps the only notification there is
        adb -s "$DEVICE" shell cmd statusbar expand-notifications < /dev/null
        sleep 2
        if [ -n "$SHOTS" ]; then adb -s "$DEVICE" exec-out screencap -p > "$SHOTS/shade.png" < /dev/null; fi
        # uiautomator cannot find it: it waits for the app to stop drawing.
        size=$(adb -s "$DEVICE" shell wm size < /dev/null | tr -d '\r' | tail -1)
        size=${size##* }
        adb -s "$DEVICE" shell input tap $((${size%x*} * 2 / 5)) $((${size#*x} * 32 / 100)) < /dev/null ;;
      *FLOW_SHOT*)
        if [ -n "$SHOTS" ]; then
          sleep 0.7
          adb -s "$DEVICE" exec-out screencap -p > "$SHOTS/${line##* }.png" < /dev/null
        fi ;;
      esac
    done
  # A main() that throws registers no tests, and none failing reads as a pass.
  # Seven tests, plus setUpAll and tearDownAll.
  grep -q '+9: All tests passed' "$LOG"
  exit
fi

export DEVICE=${1:?give an emulator id, e.g. emulator-5554}
export SHOTS=${2:-}
case "$DEVICE" in emulator-*) ;; *) echo "emulators only" >&2; exit 1 ;; esac
flutter build apk --debug --target integration_test/flows_test.dart
# Airplane mode: nothing can reach production. The local emulators come in
# over adb instead of the network.
adb -s "$DEVICE" shell cmd connectivity airplane-mode enable
adb -s "$DEVICE" reverse tcp:8080 tcp:8080
adb -s "$DEVICE" reverse tcp:9099 tcp:9099
adb -s "$DEVICE" reverse tcp:5001 tcp:5001
adb -s "$DEVICE" shell cmd statusbar collapse
adb -s "$DEVICE" uninstall com.pahadilabs.bhajan_sangraha > /dev/null || true # nothing left from last time
adb -s "$DEVICE" install -g "$APK"
CONFIG=$(mktemp -d)
cp firestore.rules firestore.indexes.json "$CONFIG"
cp -R functions "$CONFIG/functions"
cat > "$CONFIG/firebase.json" <<'J'
{"functions":{"source":"functions"},
 "firestore":{"rules":"firestore.rules","indexes":"firestore.indexes.json"},
 "emulators":{"functions":{"port":5001},"auth":{"port":9099},"firestore":{"port":8080},"ui":{"enabled":false}}}
J
firebase emulators:exec --config "$CONFIG/firebase.json" --only auth,firestore,functions \
  --project bhajan-sangraha-pahadilabs "'$PWD/tool/run_flow_tests.sh' --drive"
