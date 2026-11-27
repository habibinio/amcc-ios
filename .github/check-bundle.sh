#!/usr/bin/env bash
# Checks a built AMCC.app against the App Store list. Used by both workflows:
#
#   .github/check-bundle.sh <AMCC.app> <staging|production|custom> [release]
#
# The second argument is the server the build must talk to ("custom" when the
# repository's SUPABASE_URL / SUPABASE_ANON_KEY secrets override it). With
# "release" it also checks the binary: no demo data, and which required-reason
# APIs it calls against what the privacy manifest declares.
# Prints one line per check, adds them to the job summary, exits 1 on a failure.

set -u
app="$1"
want="$2"
mode="${3:-debug}"
plist="$app/Info.plist"
summary="${GITHUB_STEP_SUMMARY:-/dev/null}"
fail=0

staging_ref="prmqhjnjflqfixdtfdak"
production_ref="mnfphphvplzlhgcoincb"

pb() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist" 2> /dev/null; }
ok() { echo "ok      $1"; echo "- ok: $1" >> "$summary"; }
bad() { echo "::error::$1"; echo "- **FAILED: $1**" >> "$summary"; fail=1; }
note() { echo "note    $1"; echo "- note: $1" >> "$summary"; }

echo "### App bundle checks ($mode build, $(basename "$app"))" >> "$summary"

if [ ! -f "$plist" ]; then
  bad "No Info.plist at $plist"
  exit 1
fi

# Version and build: one to three numbers, as App Store Connect wants.
short=$(pb CFBundleShortVersionString)
build=$(pb CFBundleVersion)
if [[ "$short" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]] && [[ "$build" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]]; then
  ok "Version $short, build $build"
else
  bad "Version '$short' / build '$build' are not plain numbers"
fi

bundle_id=$(pb CFBundleIdentifier)
ok "Bundle id $bundle_id, name '$(pb CFBundleDisplayName)'"

if [ "$(pb ITSAppUsesNonExemptEncryption)" = "false" ]; then
  ok "ITSAppUsesNonExemptEncryption = NO (HTTPS only, exempt)"
else
  bad "ITSAppUsesNonExemptEncryption is not set to NO"
fi

if pb UILaunchScreen > /dev/null; then
  ok "Launch screen (UILaunchScreen, colour $(pb UILaunchScreen:UIColorName))"
else
  bad "No launch screen (UILaunchScreen)"
fi

icon_name=$(pb CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName)
icon_files=$(find "$app" -maxdepth 1 -name 'AppIcon*.png' | wc -l | tr -d ' ')
if [ "$icon_name" = "AppIcon" ] && [ "$icon_files" -gt 0 ]; then
  ok "App icon: $icon_files PNGs plus the catalog ($(find "$app" -maxdepth 1 -name 'AppIcon*.png' -exec basename {} \; | sort | tr '\n' ' '))"
else
  bad "App icon missing (CFBundleIconName='$icon_name', $icon_files PNGs)"
fi

manifest="$app/PrivacyInfo.xcprivacy"
if [ -f "$manifest" ] && plutil -lint "$manifest" > /dev/null; then
  tracking=$(plutil -extract NSPrivacyTracking raw "$manifest" 2> /dev/null)
  ok "Privacy manifest present and valid (tracking: $tracking)"
else
  bad "PrivacyInfo.xcprivacy missing from the bundle or not a valid plist"
fi

# The app uses no camera, photos, location, microphone or contacts, so it
# must not ask for them. Add the key AND update this list if that changes.
for key in NSCameraUsageDescription NSPhotoLibraryUsageDescription NSPhotoLibraryAddUsageDescription \
           NSLocationWhenInUseUsageDescription NSLocationAlwaysAndWhenInUseUsageDescription \
           NSMicrophoneUsageDescription NSContactsUsageDescription NSFaceIDUsageDescription \
           NSUserTrackingUsageDescription; do
  if pb "$key" > /dev/null; then bad "Info.plist asks for $key, which the app does not use"; fi
done
ok "No camera, photo, location, microphone, contacts or tracking permission strings (none used)"

url=$(pb AMCCSupabaseURL)
server=$(pb AMCCServerName)
case "$want" in
  staging)
    if [[ "$url" == *"$staging_ref"* ]] && [[ "$url" != *"$production_ref"* ]] && [ "$server" = "Staging" ]; then
      ok "Talks to the STAGING project ($url)"
    else
      bad "Expected the staging project, found '$url' ($server)"
    fi ;;
  production)
    if [[ "$url" == *"$production_ref"* ]] && [ "$server" = "Production" ]; then
      ok "Talks to the PRODUCTION project ($url)"
    else
      bad "A release build must talk to production; found '$url' ($server)"
    fi ;;
  custom)
    note "Server from the repository secrets: $url ($server)" ;;
esac

if [ "$mode" = release ]; then
  binary="$app/$(pb CFBundleExecutable)"

  # Demo mode and its sample data exist in Debug builds only.
  hits=$(strings -a "$binary" | grep -E 'Sample Member|Sample Partner|sample-data-marker|demo-household|Aqua Fit is filling' | sort -u)
  if [ -z "$hits" ]; then
    ok "No demo data in the release binary"
  else
    bad "Demo data found in the release binary: $(echo "$hits" | tr '\n' '|')"
  fi

  archs=$(lipo -archs "$binary" 2> /dev/null)
  ok "Architectures: $archs; app size $(du -sh "$app" | cut -f1)"

  # Required-reason APIs (Apple: "Describing use of required reason API").
  # The symbols the binary imports, by category, against the manifest.
  declared=$(plutil -convert json -o - "$manifest" 2> /dev/null | tr ',' '\n' | grep -o 'NSPrivacyAccessedAPICategory[A-Za-z]*' | sort -u)
  symbols=$(nm -u "$binary" 2> /dev/null)
  check_api() {  # <category> <regex of symbols>
    local found
    found=$(echo "$symbols" | grep -E "$2" | sort -u | tr '\n' ' ')
    [ -z "$found" ] && return
    if echo "$declared" | grep -qx "NSPrivacyAccessedAPICategory$1"; then
      ok "Required-reason API $1 used and declared ($found)"
    else
      bad "Required-reason API $1 used but NOT declared in PrivacyInfo.xcprivacy: $found"
    fi
  }
  check_api UserDefaults 'NSUserDefaults'
  check_api FileTimestamp '_(stat|fstat|lstat|fstatat|getattrlist|getattrlistbulk|fgetattrlist|getattrlistat)$|NSFileCreationDate|NSFileModificationDate|NSURLCreationDateKey|NSURLContentModificationDateKey|NSURLContentAccessDateKey|NSURLAttributeModificationDateKey'
  check_api SystemBootTime '_mach_absolute_time$|systemUptime'
  check_api DiskSpace '_(statfs|statvfs|fstatfs|fstatvfs)$|NSURLVolumeAvailableCapacity|NSFileSystemFreeSize|NSFileSystemSize'
  check_api ActiveKeyboards 'activeInputModes'
fi

echo >> "$summary"
exit $fail
