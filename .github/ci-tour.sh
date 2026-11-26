# Helpers for the screen-tour steps in .github/workflows/ios.yml.
# Sourced by those steps, not run on its own. Needs PROJECT, SCHEME and
# DERIVED_DATA from the job's environment.

simctl=$(xcrun -f simctl)
app_path="$DERIVED_DATA/Build/Products/Debug-iphonesimulator/AMCC.app"
mkdir -p build/screens-direct

# prepare_device <udid>: booted, no "slide to type" tip, a tidy status bar
# whose clock matches the demo's (5:30pm), and one launch of the app first so
# the tour's first launch is not a cold one (a cold launch timed out once).
prepare_device() {
  echo "$(date -u +%T) booting $1"
  "$simctl" bootstatus "$1" -b > /dev/null
  echo "$(date -u +%T) booted; status bar and keyboard settings"
  "$simctl" spawn "$1" defaults write com.apple.keyboard.preferences \
    DidShowContinuousPathIntroduction -bool true || true
  "$simctl" status_bar "$1" override --time "5:30" \
    --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 \
    --batteryState charged --batteryLevel 100 || true
  echo "$(date -u +%T) warm-up launch"
  "$simctl" install "$1" "$app_path"
  "$simctl" launch "$1" org.amcc.member -AMCCDemo YES > /dev/null || true
  sleep 10
  "$simctl" terminate "$1" org.amcc.member || true
  echo "$(date -u +%T) device ready"
}

# tour <udid> <appearance> <tour> <name tag> <result bundle>
# Sets the phone's appearance, then runs UITests/ScreenTour.swift, which
# reads the TEST_RUNNER_* values (xcodebuild strips the prefix).
tour() {
  "$simctl" ui "$1" appearance "$2"
  TEST_RUNNER_AMCC_APPEARANCE="$2" \
  TEST_RUNNER_AMCC_TOUR="$3" \
  TEST_RUNNER_AMCC_DEVICE_TAG="$4" \
  TEST_RUNNER_AMCC_SCREENSHOT_DIR="$PWD/build/screens-direct" \
  xcodebuild test-without-building \
    -project "$PROJECT" -scheme "$SCHEME" \
    -configuration Debug \
    -destination "id=$1" \
    -derivedDataPath "$DERIVED_DATA" \
    -clonedSourcePackagesDirPath .spm \
    -only-testing:AMCCUITests \
    -resultBundlePath "$5" \
    CODE_SIGNING_ALLOWED=NO
}
