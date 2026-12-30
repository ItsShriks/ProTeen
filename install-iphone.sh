#!/bin/bash
# Puts ProTeen on an iPhone that's connected to this Mac. Run it again to update or renew the app.
# Everything it downloads goes into ~/ProTeen-iPhone. It never needs an administrator password.
set -uo pipefail

REPO="https://github.com/ItsShriks/ProTeen.git"
HOME_DIR="${PROTEEN_HOME:-$HOME/ProTeen-iPhone}"
APP_DIR="$HOME_DIR/app"
LOG="$HOME_DIR/install.log"
OWNER_TEAM="86XZJBYW86"   # the app ID in the project belongs to this Apple account
APP_ID="com.itsshriks.proteen"

step() { printf '\n\033[1;32m▸ %s\033[0m\n' "$1"; }
say()  { printf '  %s\n' "$1"; }
stop() {
  printf '\n\033[1;31m✕ %s\033[0m\n' "$1"; shift
  for line in "$@"; do say "$line"; done
  exit 1
}
# Runs a command quietly; its output goes to the log
quiet() { "$@" >>"$LOG" 2>&1; }

check_mac() {
  [ "$(uname)" = Darwin ] || stop "This only works on a Mac." "Apple doesn't allow building iPhone apps on Windows or Linux."
  [ "$(id -u)" != 0 ] || stop "Please run this without sudo."
  mkdir -p "$HOME_DIR" || stop "Couldn't create the folder $HOME_DIR."
  : >"$LOG"
}

check_xcode() {
  step "Looking for Xcode"
  if [ ! -d /Applications/Xcode.app ]; then
    open "macappstore://apps.apple.com/app/id497799835" 2>/dev/null
    stop "Xcode is missing." \
      "The App Store is opening. Install Xcode there (free, but a big download)." \
      "Then open Xcode once, agree to its terms, and wait until it has finished setting up." \
      "After that, run this command again."
  fi
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  if ! quiet xcodebuild -license check || ! quiet xcodebuild -checkFirstLaunchStatus; then
    open -a Xcode
    stop "Xcode hasn't finished its setup." \
      "Xcode is opening. Agree to its terms and let it install what it asks for." \
      "After that, run this command again."
  fi
  say "Found."
}

get_code() {
  step "Downloading ProTeen"
  if [ -d "$APP_DIR/.git" ]; then
    # This copy belongs to the installer, so changes it made last time can go
    quiet git -C "$APP_DIR" checkout -- mobile/ios &&
      quiet git -C "$APP_DIR" pull --ff-only || stop "Couldn't update ProTeen." "Check your internet connection and try again. Details: $LOG"
  else
    quiet git clone --depth 1 "$REPO" "$APP_DIR" || stop "Couldn't download ProTeen." "Check your internet connection and try again. Details: $LOG"
  fi
  say "Done."
}

# The app is put together with Node. If it's missing, a copy goes into the ProTeen-iPhone folder.
get_node() {
  local major=0 arch name sums
  command -v node >/dev/null && major=$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)
  [ "$major" -ge 24 ] 2>/dev/null && return
  export PATH="$HOME_DIR/node/bin:$PATH"
  [ -x "$HOME_DIR/node/bin/node" ] && return
  step "Downloading a building tool (Node.js)"
  arch=x64; [ "$(uname -m)" = arm64 ] && arch=arm64
  sums=$(curl -fsSL https://nodejs.org/dist/latest-v24.x/SHASUMS256.txt | grep "darwin-$arch.tar.gz") || stop "Couldn't reach nodejs.org." "Check your internet connection and try again."
  name=${sums##* }
  curl -fsSL -o "$HOME_DIR/$name" "https://nodejs.org/dist/latest-v24.x/$name" || stop "The download from nodejs.org failed." "Please try again."
  (cd "$HOME_DIR" && echo "$sums" | shasum -a 256 -c - >>"$LOG" 2>&1) || stop "The download from nodejs.org was damaged." "Please try again."
  mkdir -p "$HOME_DIR/node" && tar -xzf "$HOME_DIR/$name" -C "$HOME_DIR/node" --strip-components 1 || stop "Couldn't unpack Node.js." "Is the disk full?"
  rm -f "${HOME_DIR:?}/${name:?}"
  say "Done."
}

prepare_app() {
  step "Preparing the app"
  cd "$APP_DIR/mobile" || stop "The download is incomplete." "Delete the folder $HOME_DIR and try again."
  quiet npm ci --no-audit --no-fund && quiet npm run build && quiet npx cap sync ios ||
    stop "Preparing the app failed." "Please try again. Details: $LOG"
  say "Done."
}

find_team() {
  defaults export com.apple.dt.Xcode - 2>/dev/null | /usr/bin/python3 -c '
import plistlib, sys
try: data = plistlib.loads(sys.stdin.buffer.read())
except Exception: sys.exit()
teams = [t for group in (data.get("IDEProvisioningTeamByIdentifier") or {}).values() for t in group if t.get("teamID")]
teams.sort(key=lambda t: bool(t.get("isFreeProvisioningTeam")))  # a paid account first: its apps last a year
if teams: print(teams[0]["teamID"])'
}

wait_for_team() {
  step "Looking for your Apple Account in Xcode"
  TEAM="${PROTEEN_TEAM:-$(find_team)}"
  if [ -z "$TEAM" ]; then
    open -a Xcode
    say "Xcode is opening. Please add your Apple Account there (the free one from your iPhone is fine):"
    say "  1. In the menu bar at the top, click Xcode, then Settings"
    say "  2. Click Accounts (or Apple Accounts), then + or Add Apple Account"
    say "  3. Sign in, then come back here. This continues by itself."
    local tries=0
    while [ -z "$TEAM" ]; do
      tries=$((tries + 1)); [ $tries -gt 180 ] && stop "No Apple Account found after 15 minutes." "Add it in Xcode, quit Xcode, and run this command again."
      sleep 5; TEAM=$(find_team)
    done
  fi
  say "Found."
}

# Prints "state<tab>id<tab>name" of the best connected iPhone. States: ready, pair, devmode
find_iphone() {
  local list="$HOME_DIR/devices.json"
  echo '{}' >"$list"
  xcrun devicectl list devices --timeout 10 --json-output "$list" >>"$LOG" 2>&1
  /usr/bin/python3 - "$list" <<'PY'
import json, sys
found = []
for d in json.load(open(sys.argv[1])).get("result", {}).get("devices", []):
    hard, link, soft = d.get("hardwareProperties", {}), d.get("connectionProperties", {}), d.get("deviceProperties", {})
    if hard.get("platform") != "iOS" or hard.get("deviceType") != "iPhone" or hard.get("reality") == "simulated": continue
    if not link.get("transportType"): continue  # known, but not connected now
    state = "pair" if link.get("pairingState") != "paired" else "ready" if soft.get("developerModeStatus") == "enabled" else "devmode"
    found.append((link["transportType"] != "wired", state != "ready", state, hard.get("udid") or d["identifier"], soft.get("name") or "iPhone"))
if found: print("\t".join(sorted(found)[0][2:]))
PY
}

wait_for_iphone() {
  step "Looking for your iPhone"
  local told="" tries=0 state name
  while :; do
    IFS=$'\t' read -r state PHONE name <<<"$(find_iphone)"
    [ "$state" = ready ] && break
    if [ "$told" != "${state:-none}" ]; then
      case "$state" in
        pair)
          say "Unlock your iPhone. If it asks, tap Trust and enter your iPhone passcode."
          quiet xcrun devicectl manage pair --device "$PHONE" ;;
        devmode)
          say "Your iPhone needs Developer Mode. On the iPhone:"
          say "  1. Open Settings > Privacy & Security, scroll to the very bottom, tap Developer Mode"
          say "  2. Turn it on and tap Restart"
          say "  3. After the restart, unlock the iPhone and tap Turn On"
          say "  If Developer Mode isn't in the list, open Xcode with the iPhone connected and look again." ;;
        *) say "Connect your iPhone to this Mac with a cable and unlock it. If it asks, tap Trust." ;;
      esac
      say "This continues by itself."
      told="${state:-none}"
    fi
    tries=$((tries + 1)); [ $tries -gt 180 ] && stop "No iPhone is ready yet." "Follow the steps above, then run this command again."
    sleep 5
  done
  say "Found: $name"
}

build_app() {
  xcodebuild -project ios/App/App.xcodeproj -scheme App -configuration Debug -destination "id=$PHONE" \
    -derivedDataPath "$HOME_DIR/build" -allowProvisioningUpdates -allowProvisioningDeviceRegistration build >"$HOME_DIR/build.log" 2>&1
}

build() {
  step "Building the app (a few minutes the first time)"
  say "If your Mac asks to use the key \"Apple Development\", enter your Mac password and click Always Allow."
  BUILT_ID="$APP_ID"
  if [ "$TEAM" != "$OWNER_TEAM" ]; then
    # An app ID belongs to one Apple account, so everyone else gets their own
    BUILT_ID="$APP_ID.$(echo "$TEAM" | tr '[:upper:]' '[:lower:]')"
    sed -i '' -e "s/$OWNER_TEAM/$TEAM/g" -e "s/PRODUCT_BUNDLE_IDENTIFIER = $APP_ID;/PRODUCT_BUNDLE_IDENTIFIER = $BUILT_ID;/" ios/App/App.xcodeproj/project.pbxproj
  fi
  build_app && { say "Done."; return; }
  if grep -qE 'iOS [0-9.]+ is not installed|platform is not installed' "$HOME_DIR/build.log"; then
    step "Downloading Apple's iOS files for Xcode (several gigabytes, please be patient)"
    xcodebuild -downloadPlatform iOS || stop "The download failed." "Please run this command again."
    build_app && { say "Done."; return; }
  fi
  local why; why=$(grep -E 'error:' "$HOME_DIR/build.log" | sort -u | head -3)
  case "$why" in
    *"No Account"*|*"session"*|*"log in"*|*"credentials"*) stop "Apple wants you to sign in again." "Open Xcode > Settings > Accounts, sign in, and run this command again." ;;
    *"maximum"*|*"exceeded"*) stop "Your free Apple Account has reached a limit." "Free accounts can only register a few apps a week. Try again in a week." ;;
    *) stop "Building the app failed." "$why" "Try once more. If it fails again, send this file to the person who gave you the app: $HOME_DIR/build.log" ;;
  esac
}

install() {
  step "Putting ProTeen on your iPhone"
  say "Keep the iPhone unlocked."
  local app="$HOME_DIR/build/Build/Products/Debug-iphoneos/App.app" tries=0
  while ! xcrun devicectl device install app --timeout 60 --device "$PHONE" "$app" >"$HOME_DIR/phone.log" 2>&1; do
    grep -qi 'maximum number' "$HOME_DIR/phone.log" &&
      stop "Your iPhone already has 3 apps installed this way." "That's the limit for free Apple Accounts. Delete one of them and run this command again."
    tries=$((tries + 1)); [ $tries -ge 5 ] && stop "The iPhone didn't answer." "Unlock it, check the cable, and run this command again. Details: $HOME_DIR/phone.log"
    sleep 5
  done
  printf '\n\033[1;32m✓ ProTeen is on your iPhone.\033[0m\n'
  if ! quiet xcrun devicectl device process launch --timeout 30 --device "$PHONE" "$BUILT_ID"; then
    say "If ProTeen doesn't open, iPhone wants to know that you trust it:"
    say "  1. On the iPhone, open Settings > General > VPN & Device Management"
    say "  2. Tap your Apple Account, then Trust"
    say "  3. Open ProTeen"
  fi
  say "With a free Apple Account the app works for 7 days. Then run the same command again: your plan stays."
}

main() {
  printf '\033[1mProTeen for iPhone\033[0m\n'
  check_mac
  check_xcode
  get_code
  get_node
  prepare_app
  wait_for_team
  wait_for_iphone
  build
  install
}

main "$@"
