#!/usr/bin/env bash
# Patches the freshly generated Flutter iOS project for K2Ran: links the Blood
# static library, raises the deployment target to Blood's iOS floor (17.4),
# sets the display name and locks orientation to landscape.
set -euo pipefail

cd "$(dirname "$0")/.."

lib_path="${1:-core/build/libk2ran_core.a}"
if [ ! -f "$lib_path" ]; then
  echo "Missing Blood static library: $lib_path" >&2
  exit 1
fi

cp "$lib_path" ios/Flutter/libk2ran_core.a

plist="ios/Runner/Info.plist"
PB=/usr/libexec/PlistBuddy

if $PB -c "Print :CFBundleDisplayName" "$plist" >/dev/null 2>&1; then
  $PB -c "Set :CFBundleDisplayName K2Ran" "$plist"
else
  $PB -c "Add :CFBundleDisplayName string K2Ran" "$plist"
fi

set_landscape() {
  local key="$1"
  $PB -c "Delete :$key" "$plist" >/dev/null 2>&1 || true
  $PB -c "Add :$key array" "$plist"
  $PB -c "Add :$key:0 string UIInterfaceOrientationLandscapeLeft" "$plist"
  $PB -c "Add :$key:1 string UIInterfaceOrientationLandscapeRight" "$plist"
}
set_landscape "UISupportedInterfaceOrientations"
set_landscape "UISupportedInterfaceOrientations~ipad"

for cfg in ios/Flutter/Debug.xcconfig ios/Flutter/Release.xcconfig ios/Flutter/Profile.xcconfig; do
  if [ -f "$cfg" ]; then
    cat >> "$cfg" <<'EOF'

IPHONEOS_DEPLOYMENT_TARGET=17.4
DEAD_CODE_STRIPPING=NO
OTHER_LDFLAGS=$(inherited) -force_load $(PROJECT_DIR)/Flutter/libk2ran_core.a
EOF
  fi
done

pbx="ios/Runner.xcodeproj/project.pbxproj"
sed -i '' -E 's/IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;/IPHONEOS_DEPLOYMENT_TARGET = 17.4;/g' "$pbx"

if [ -f ios/Podfile ]; then
  sed -i '' -E "s/^# *platform :ios, '[0-9.]+'/platform :ios, '17.4'/" ios/Podfile
  sed -i '' -E "s/^platform :ios, '[0-9.]+'/platform :ios, '17.4'/" ios/Podfile
fi

echo "Prepared iOS project with $(basename "$lib_path")"
