#!/bin/zsh
# Captures raw App Store screenshots from booted simulators.
# Usage: [SCREEN=<display id>] store/capture.sh <simulator-udid> <folder-name>
set -e
cd "$(dirname "$0")/.."
UDID=$1; NAME=$2
APP=build/DerivedData/Build/Products/Debug-iphonesimulator/Loqui.app
OUT=store/screenshots/raw/$NAME
mkdir -p $OUT
xcrun simctl status_bar $UDID override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100
xcrun simctl ui $UDID appearance light
xcrun simctl install $UDID $APP
shot() {
  local file=$1; shift
  xcrun simctl terminate $UDID com.welshofer.loqui 2>/dev/null || true
  xcrun simctl launch $UDID com.welshofer.loqui -DemoData YES "$@" >/dev/null
  sleep ${WAIT:-4}
  xcrun simctl io $UDID screenshot ${SCREEN:+--display=$SCREEN} $OUT/$file.png >/dev/null 2>&1
  echo "$OUT/$file.png"
}
shot 1-today     -UITab today
shot 2-speak     -UITab phrases -UIScreen "speak:Mēns sāna in corpore sānō." -DemoHeard "mens sana in corpo sano"
shot 3-practice  -UITab lessons -UIScreen practice:9 -UIExercise build
shot 4-lesson    -UITab lessons -UIScreen lesson:9
shot 5-word      -UITab library -UIScreen word:amo
shot 6-reader    -UITab library -UIScreen reading:carpe-diem
shot 7-phrases   -UITab phrases
