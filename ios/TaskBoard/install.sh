#!/bin/bash
# TaskBoard installer. Builds the app and puts it on your plugged-in iPhone.
# Run it again any time (e.g. every 7 days) to reinstall. Your tasks are safe in Reminders.
set -u
cd "$(dirname "$0")"

say()  { printf "\n\033[1;33m▶ %s\033[0m\n" "$1"; }
ok()   { printf "\033[1;32m✔ %s\033[0m\n" "$1"; }
stop() { printf "\n\033[1;31m✋ %s\033[0m\n\n" "$1"; exit 1; }

BUNDLE_ID="${BUNDLE_ID:-com.echtconstruction.taskboard}"

# 1. Xcode
say "Checking Xcode"
XCODE_APP=$(ls -d /Applications/Xcode*.app 2>/dev/null | sort -V | tail -1)
[ -n "$XCODE_APP" ] || stop "Xcode isn't in Applications yet. Install it from the App Store, then run this again."
if ! xcode-select -p 2>/dev/null | grep -q "Xcode"; then
  echo "Pointing the Mac at $XCODE_APP (your Mac password may be asked for; you won't see it as you type)."
  sudo xcode-select -s "$XCODE_APP/Contents/Developer" || stop "Couldn't select Xcode."
fi
if ! xcodebuild -checkFirstLaunchStatus >/dev/null 2>&1; then
  echo "Finishing Xcode's first-time setup (your password may be asked for)..."
  sudo xcodebuild -license accept >/dev/null 2>&1
  sudo xcodebuild -runFirstLaunch || stop "Xcode setup didn't finish. Open Xcode once, let it install extras, then run this again."
fi
ok "$(xcodebuild -version | head -1)"

# 2. Apple ID in Xcode
say "Checking your Apple ID in Xcode"
TEAM_ID="${TEAM_ID:-}"
if [ -z "$TEAM_ID" ]; then
  TEAM_ID=$( { defaults read com.apple.dt.Xcode IDEProvisioningTeamByIdentifier 2>/dev/null
               defaults read com.apple.dt.Xcode IDEProvisioningTeams 2>/dev/null; } \
             | grep -Eo 'teamID = "?[A-Z0-9]{10}' | grep -Eo '[A-Z0-9]{10}$' | head -1)
fi
if [ -z "$TEAM_ID" ]; then
  open -a "$XCODE_APP"
  stop "Xcode doesn't know your Apple ID yet. In Xcode: Xcode menu → Settings → Accounts → + → Apple ID → sign in.
   Then close Settings and run this again."
fi
ok "Team $TEAM_ID"

# 3. iPhone
say "Looking for your iPhone"
TMP=$(mktemp -d)
xcrun devicectl list devices --json-output "$TMP/devices.json" >/dev/null 2>&1
COUNT=$(plutil -extract result.devices raw "$TMP/devices.json" 2>/dev/null || echo 0)
DEVICE_ID=""; UDID=""; NAME=""
for ((i=0; i<COUNT; i++)); do
  platform=$(plutil -extract "result.devices.$i.hardwareProperties.platform" raw "$TMP/devices.json" 2>/dev/null)
  type=$(plutil -extract "result.devices.$i.hardwareProperties.deviceType" raw "$TMP/devices.json" 2>/dev/null)
  if [ "$platform" = "iOS" ] && [ "$type" = "iPhone" ]; then
    DEVICE_ID=$(plutil -extract "result.devices.$i.identifier" raw "$TMP/devices.json")
    UDID=$(plutil -extract "result.devices.$i.hardwareProperties.udid" raw "$TMP/devices.json")
    NAME=$(plutil -extract "result.devices.$i.deviceProperties.name" raw "$TMP/devices.json" 2>/dev/null)
    break
  fi
done
[ -n "$UDID" ] || stop "No iPhone found. Plug it in with a cable, unlock it, and tap Trust. Then run this again."
ok "Found ${NAME:-your iPhone}"

# 4. Build
say "Building TaskBoard (first time takes a few minutes)"
LOG="$TMP/build.log"
xcodebuild build \
  -project TaskBoard.xcodeproj -scheme TaskBoard -configuration Debug \
  -destination "id=$UDID" -derivedDataPath build \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM="$TEAM_ID" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" CODE_SIGN_STYLE=Automatic \
  >"$LOG" 2>&1
if ! grep -q "BUILD SUCCEEDED" "$LOG"; then
  grep -E "error:" "$LOG" | sort -u | head -15
  if grep -qiE "developer mode" "$LOG"; then
    stop "Turn on Developer Mode on the iPhone: Settings → Privacy & Security → Developer Mode → On. It restarts. Then run this again."
  elif grep -qiE "bundle identifier|is not available|cannot be registered" "$LOG"; then
    stop "That app ID is taken. Run this again like this:
   BUNDLE_ID=com.echtconstruction.taskboard.$(whoami) bash \"$0\""
  elif grep -qiE "locked|unlock" "$LOG"; then
    stop "Unlock your iPhone and keep it unlocked, then run this again."
  fi
  stop "The build failed. Full log: $LOG
   Send Claude the red lines above (or a screenshot)."
fi
ok "Built"

# 5. Install and open
say "Installing on ${NAME:-your iPhone}"
APP="build/Build/Products/Debug-iphoneos/TaskBoard.app"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP" >"$TMP/install.log" 2>&1 \
  || { tail -5 "$TMP/install.log"; stop "Install failed. Unlock the phone, check Developer Mode is on, then run this again."; }
ok "Installed"

if xcrun devicectl device process launch --device "$DEVICE_ID" "$BUNDLE_ID" >"$TMP/launch.log" 2>&1; then
  ok "TaskBoard is open on your phone"
else
  printf "\n\033[1;33mOne last tap on the phone (first time only):\033[0m\n"
  echo "   Settings → General → VPN & Device Management → your Apple ID → Trust"
  echo "   Then open TaskBoard from the home screen."
fi

cat <<'DONE'

Next, on the phone:
  1. Tap Allow for Reminders (and Alarms, Microphone, Speech when asked).
  2. Tap the gear → paste your Claude key → Save key.

Every 7 days: plug in and run the same command again.
DONE
