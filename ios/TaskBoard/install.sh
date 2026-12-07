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

# 2. Apple ID / signing team
say "Checking your Apple ID in Xcode"
TEAM_FILE="$HOME/.taskboard-team"
PBX="TaskBoard.xcodeproj/project.pbxproj"
find_team() {
  local t=""
  # a) remembered from a previous run
  [ -s "$TEAM_FILE" ] && t=$(grep -Eo '^[A-Z0-9]{10}' "$TEAM_FILE" | head -1)
  # b) the team you picked for this project in Xcode
  [ -z "$t" ] && t=$(grep -Eo 'DEVELOPMENT_TEAM = "?[A-Z0-9]{10}' "$PBX" | grep -Eo '[A-Z0-9]{10}$' | head -1)
  # c) Xcode's settings (the key moves between Xcode versions, so search all of them)
  [ -z "$t" ] && t=$(defaults read com.apple.dt.Xcode 2>/dev/null \
      | grep -Eio 'team_?id"? *= *"?[A-Z0-9]{10}' | grep -Eo '[A-Z0-9]{10}$' | head -1)
  # d) an Apple Development signing certificate in the keychain
  [ -z "$t" ] && t=$(security find-certificate -c "Apple Development" -p 2>/dev/null \
      | openssl x509 -noout -subject 2>/dev/null | grep -Eo 'OU *= *[A-Z0-9]{10}' | grep -Eo '[A-Z0-9]{10}$' | head -1)
  echo "$t"
}
TEAM_ID="${TEAM_ID:-$(find_team)}"
if [ -z "$TEAM_ID" ]; then
  open "TaskBoard.xcodeproj"
  stop "I opened TaskBoard in Xcode. Pick your team there once:
   1. In Xcode's left column, click the blue TaskBoard icon at the very top.
   2. In the middle, click the 'Signing & Capabilities' tab.
   3. Next to 'Team', choose your name (Personal Team).
      Not in the list? Choose 'Add an Account…' and sign in there.
   4. Come back here, press the up arrow key, then Return."
fi
echo "$TEAM_ID" > "$TEAM_FILE"
# Put the project file back as downloaded so future updates download cleanly.
git checkout -q -- "$PBX" 2>/dev/null || true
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

# 4. Keychain (the Mac signs the app with a certificate kept in your login keychain)
say "Unlocking your keychain"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
echo "Type your Mac login password (the one that unlocks the Mac). Nothing shows as you type."
if ! security unlock-keychain "$KEYCHAIN"; then
  stop "That password didn't unlock the keychain.
   - Try again with your Mac login password (not your Apple ID password).
   - Changed your Mac password at some point? Try the old one.
   - If none work: open Keychain Access → Keychain Access menu → Settings…
     → Reset Default Keychains…, then restart the Mac and run this again.
     (Passwords saved only on this Mac will need typing in again. iCloud Keychain is not affected.)"
fi
ok "Keychain unlocked"
echo "If a box asks to use the keychain while building: type the same password and click 'Always Allow'."

# 5. Build
say "Building TaskBoard (first time takes a few minutes)"
LOG="$TMP/build.log"
xcodebuild build \
  -project TaskBoard.xcodeproj -scheme TaskBoard -configuration Debug \
  -destination "id=$UDID" -derivedDataPath build \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM="$TEAM_ID" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" CODE_SIGN_STYLE=Automatic \
  >"$LOG" 2>&1
if ! grep -q "BUILD SUCCEEDED" "$LOG"; then
  if grep -q "error:" "$LOG"; then
    grep -E "error:" "$LOG" | sort -u | head -15
  else
    tail -20 "$LOG"
  fi
  if grep -qiE "errSecInternalComponent|User interaction is not allowed|keychain" "$LOG"; then
    stop "The Mac couldn't use your keychain to sign the app.
   Run this again. When a box asks for the keychain password, type your Mac login password
   and click 'Always Allow' (it may ask 2–3 times)."
  elif grep -qiE "developer mode" "$LOG"; then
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

# 6. Install and open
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
