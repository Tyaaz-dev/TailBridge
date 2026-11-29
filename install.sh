#!/bin/bash
# TailBridge installer – run from the repository folder:  ./install.sh
# Options:  --no-menubar   skip SwiftBar (menu bar icon)
#           --yes          answer all questions with the default
set -e

REPO="$(cd "$(dirname "$0")" && pwd)"
APP_SUPPORT="$HOME/Library/Application Support/TailBridge"
CONF_DIR="$HOME/.config/tailbridge"
CONF="$CONF_DIR/config"
APP="/Applications/TailBridge.app"
[ -w /Applications ] || { mkdir -p "$HOME/Applications"; APP="$HOME/Applications/TailBridge.app"; }
WITH_MENUBAR=1; ASSUME_YES=0
for a in "$@"; do
  case "$a" in --no-menubar) WITH_MENUBAR=0 ;; --yes|-y) ASSUME_YES=1 ;; esac
done

bold() { printf '\033[1m%s\033[0m\n' "$1"; }
step() { printf '\n\033[1;34m==>\033[0m \033[1m%s\033[0m\n' "$1"; }
ok()   { printf '    \033[32m✓\033[0m %s\n' "$1"; }
warn() { printf '    \033[33m!\033[0m %s\n' "$1"; }
ask()  {  # ask "Question" default -> REPLY
  if [ "$ASSUME_YES" = 1 ]; then REPLY="$2"; return; fi
  read -r -p "    $1 [$2]: " REPLY; REPLY="${REPLY:-$2}"
}
to_trash() { [ -e "$1" ] || return 0; mv "$1" "$HOME/.Trash/$(basename "$1").$(date +%s)" 2>/dev/null || true; }

[ "$(uname)" = "Darwin" ] || { echo "TailBridge only runs on macOS."; exit 1; }
bold ""
bold "  TailBridge installer"
bold ""

# ------------------------------------------------------------------ 1. dependencies
step "1/6  Dependencies"
if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then eval "$(/usr/local/bin/brew shellenv)"
else
  warn "Homebrew is required. Install it from https://brew.sh and run ./install.sh again."
  exit 1
fi
command -v socat >/dev/null || brew install socat
ok "socat"
command -v qrencode >/dev/null || brew install qrencode
ok "qrencode (QR codes in the menu)"
if [ "$WITH_MENUBAR" = 1 ]; then
  [ -d /Applications/SwiftBar.app ] || brew install --cask swiftbar
  ok "SwiftBar (menu bar)"
fi
if [ -d /Applications/Tailscale.app ] || command -v tailscale >/dev/null; then ok "Tailscale"
else warn "Tailscale was not found – install it from https://tailscale.com/download"; fi

# ------------------------------------------------------------------ 2. files
step "2/6  Files"
mkdir -p "$APP_SUPPORT/bin" "$APP_SUPPORT/swiftbar" "$APP_SUPPORT/assets" "$APP_SUPPORT/helpers" "$CONF_DIR"
cp "$REPO/bin/tailbridge" "$APP_SUPPORT/bin/tailbridge"
cp "$REPO/swiftbar/tailbridge.10s.sh" "$APP_SUPPORT/swiftbar/tailbridge.10s.sh"
cp "$REPO/assets/AppIcon.icns" "$REPO/assets/menubar-on.png" "$REPO/assets/menubar-off.png" "$APP_SUPPORT/assets/"
# your own icons (not part of the repository): custom-icons/ in this folder or ~/.config/tailbridge/icons/
for d in "$REPO/custom-icons" "$CONF_DIR/icons"; do
  for f in AppIcon.icns menubar-on.png menubar-off.png; do
    if [ -f "$d/$f" ]; then cp "$d/$f" "$APP_SUPPORT/assets/$f"; ok "custom icon: $f"; fi
  done
done
chmod +x "$APP_SUPPORT/bin/tailbridge" "$APP_SUPPORT/swiftbar/tailbridge.10s.sh"
xattr -dr com.apple.quarantine "$APP_SUPPORT" 2>/dev/null || true
ln -sf "$APP_SUPPORT/bin/tailbridge" "$(brew --prefix)/bin/tailbridge"
printf '%s' "$REPO" > "$APP_SUPPORT/repo"                 # used by "tailbridge update"
ok "installed to ~/Library/Application Support/TailBridge"
ok "command line: tailbridge (try: tailbridge status)"

# ------------------------------------------------------------------ 3. apps
step "3/6  Apps"
set_icon() {  # set_icon APP NAME BUNDLE_ID AGENT(0/1)
  local pl="$1/Contents/Info.plist"
  cp "$APP_SUPPORT/assets/AppIcon.icns" "$1/Contents/Resources/applet.icns"
  plutil -remove CFBundleIconName "$pl" 2>/dev/null || true
  plutil -replace CFBundleName -string "$2" "$pl"
  plutil -replace CFBundleDisplayName -string "$2" "$pl"
  plutil -replace CFBundleIdentifier -string "$3" "$pl"
  if [ "$4" = 1 ]; then plutil -replace LSUIElement -bool true "$pl"; fi
  codesign --force --deep -s - "$1" >/dev/null 2>&1 || true
  touch "$1"
}
rm -rf "$APP"
osacompile -o "$APP" -e 'do shell script "\"$HOME/Library/Application Support/TailBridge/bin/tailbridge\" toggle"'
set_icon "$APP" "TailBridge" "local.tailbridge.app" 0
ok "TailBridge.app (Dock / Launchpad: one click = on/off)"

NOTIFY="$APP_SUPPORT/helpers/TailBridgeNotify.app"
rm -rf "$NOTIFY"
osacompile -o "$NOTIFY" "$REPO/helpers/TailBridgeNotify.applescript"
set_icon "$NOTIFY" "TailBridge" "local.tailbridge.notify" 1
ok "notifications with the TailBridge icon"

AUTHAPP="$APP_SUPPORT/helpers/TailBridgeAuth.app"
if xcrun --find swiftc >/dev/null 2>&1; then
  rm -rf "$AUTHAPP"; mkdir -p "$AUTHAPP/Contents/MacOS" "$AUTHAPP/Contents/Resources"
  if xcrun swiftc -O -o "$AUTHAPP/Contents/MacOS/TailBridgeAuth" "$REPO/helpers/TailBridgeAuth.swift" -framework LocalAuthentication 2>/dev/null; then
    cp "$APP_SUPPORT/assets/AppIcon.icns" "$AUTHAPP/Contents/Resources/AppIcon.icns"
    cat > "$AUTHAPP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>TailBridge</string>
  <key>CFBundleDisplayName</key><string>TailBridge</string>
  <key>CFBundleIdentifier</key><string>local.tailbridge.auth</string>
  <key>CFBundleExecutable</key><string>TailBridgeAuth</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
    codesign --force --deep -s - "$AUTHAPP" >/dev/null 2>&1 || true
    ok "Touch ID dialog with the TailBridge icon"
  else
    rm -rf "$AUTHAPP"; warn "Touch ID helper could not be compiled – the standard macOS dialog is used instead"
  fi
else
  warn "Swift compiler not found (xcode-select --install) – the standard macOS dialog is used for Touch ID"
fi
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
for a in "$APP" "$NOTIFY" "$AUTHAPP"; do [ -d "$a" ] && "$LSREG" -f "$a" 2>/dev/null || true; done
killall Dock NotificationCenter 2>/dev/null || true      # refresh icon caches

# ------------------------------------------------------------------ 4. configuration (+ migration from JellyfinBridge)
step "4/6  Configuration"
conf_set() { touch "$CONF"; grep -v "^$1=" "$CONF" > "$CONF.tmp" 2>/dev/null || true; printf '%s="%s"\n' "$1" "$2" >> "$CONF.tmp"; mv "$CONF.tmp" "$CONF"; }
OLD_TARGET="$HOME/.jellyfinbridge"; OLD_NET="$HOME/Scripts/JellyfinBridge-Eltern.conf"
if [ -f "$CONF" ]; then
  ok "keeping existing configuration ($CONF)"
elif [ -f "$OLD_TARGET" ]; then
  cp "$REPO/config.example" "$CONF"
  t=$(cat "$OLD_TARGET"); case "$t" in *:*) ;; *) t="$t:8096" ;; esac
  conf_set TARGET "$t"; conf_set LISTEN_PORT "8096"; conf_set SERVICE_NAME "Jellyfin"
  if [ -f "$OLD_NET" ]; then
    ( . "$OLD_NET"
      conf_set FIXED_LOCATION "${ELTERN_LOC:-}"; conf_set FIXED_IP "${ELTERN_IP:-}"
      conf_set HOME_LOCATION "${HOME_LOC:-Automatic}"
      if [ -n "$ELTERN_GWMAC" ]; then
        conf_set FIXED_NETWORK "$ELTERN_GWMAC"; conf_set TRUSTED_NETWORKS "$ELTERN_GWMAC"
        conf_set NETWORK_NAMES "$ELTERN_GWMAC|${ELTERN_LOC:-Eltern}"
      fi
      true )
  fi
  ok "settings taken over from JellyfinBridge"
else
  cp "$REPO/config.example" "$CONF"
  ask "Name of the service (only used for labels)" "Jellyfin"; conf_set SERVICE_NAME "$REPLY"
  ask "Address in your tailnet, e.g. 100.101.102.103:8096 (empty = set later)" ""
  if [ -n "$REPLY" ]; then
    t=$(printf '%s' "$REPLY" | sed -E 's#^https?://##; s#/.*$##'); case "$t" in *:*) ;; *) t="$t:8096" ;; esac
    conf_set TARGET "$t"
    ask "Port on this Mac for your devices" "${t##*:}"; conf_set LISTEN_PORT "$REPLY"
  fi
  ok "configuration saved to ~/.config/tailbridge/config"
fi

# old JellyfinBridge
OLD_ITEMS=""
for p in "/Applications/JellyfinBridge.app" "$HOME/Applications/JellyfinBridge.app" "$HOME/Applications/Jellyfin-Brücke.app" \
         "$HOME/Scripts/JellyfinBridge.sh" "$HOME/Scripts/SwiftBar/jellyfinbridge.10s.sh" "$HOME/Scripts/helper"; do
  [ -e "$p" ] && OLD_ITEMS="$OLD_ITEMS|$p"
done
if [ -n "$OLD_ITEMS" ]; then
  ask "An older JellyfinBridge was found. Move it to the Trash? (y/n)" "y"
  if [ "$REPLY" = y ] || [ "$REPLY" = Y ] || [ "$REPLY" = j ]; then
    pkill -f "socat TCP-LISTEN:8096," 2>/dev/null || true
    IFS='|'; for p in $OLD_ITEMS; do [ -n "$p" ] && to_trash "$p"; done; unset IFS
    for f in "$HOME/Scripts/JellyfinBridge-Setup.command" "$HOME/Scripts/JellyfinBridge-Menuleiste-Setup.command" \
             "$HOME/Scripts/JellyfinBridge-Mitteilungen-Setup.command" "$HOME/Scripts/JellyfinBridge-Icon-Update.command" \
             "$HOME/Scripts/JellyfinBridge-TouchID-Setup.command" "$HOME/Scripts/JellyfinBridge-Eltern.conf" "$HOME/.jellyfinbridge"; do
      to_trash "$f"
    done
    ok "old JellyfinBridge moved to the Trash"
  fi
fi

# ------------------------------------------------------------------ 5. menu bar
step "5/6  Menu bar"
if [ "$WITH_MENUBAR" = 1 ]; then
  PLUGDIR=$(defaults read com.ameba.SwiftBar PluginDirectory 2>/dev/null || true)
  if [ -n "$PLUGDIR" ] && [ -d "$PLUGDIR" ]; then
    ln -sf "$APP_SUPPORT/swiftbar/tailbridge.10s.sh" "$PLUGDIR/tailbridge.10s.sh"
    ok "plugin linked into your SwiftBar folder ($PLUGDIR)"
  else
    defaults write com.ameba.SwiftBar PluginDirectory -string "$APP_SUPPORT/swiftbar"
    ok "SwiftBar plugin folder set"
  fi
  killall SwiftBar 2>/dev/null || true; sleep 1; open -a SwiftBar
  ok "SwiftBar started – look for the bridge icon in your menu bar"
else
  ok "skipped (--no-menubar)"
fi

# ------------------------------------------------------------------ 6. done
step "6/6  Done"
mkdir -p "/tmp/tailbridge-$(id -u)"
printf '%s\n%s\n' "TailBridge is ready" "Click the menu bar icon or the TailBridge app to start." > "/tmp/tailbridge-$(id -u)/notify"
open -g "$NOTIFY" 2>/dev/null || true
echo ""
bold "  TailBridge is installed. 🎉"
echo "  • Menu bar: bridge icon      • App: $APP"
echo "  • Terminal: tailbridge help  • Settings: menu bar → Settings"
echo "  • Problems? Run: tailbridge doctor"
echo "  Allow notifications from TailBridge if macOS asks."
echo ""
