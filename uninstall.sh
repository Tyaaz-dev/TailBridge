#!/bin/bash
# TailBridge uninstaller – moves everything TailBridge installed to the Trash.
# Homebrew packages (socat, qrencode, SwiftBar) and macOS network locations are left untouched.

APP_SUPPORT="$HOME/Library/Application Support/TailBridge"
CONF_DIR="$HOME/.config/tailbridge"
to_trash() { [ -e "$1" ] || [ -L "$1" ] || return 0; mv "$1" "$HOME/.Trash/$(basename "$1").$(date +%s)" 2>/dev/null && echo "  moved to Trash: $1"; }

echo ""
echo "Uninstalling TailBridge …"
[ -x "$APP_SUPPORT/bin/tailbridge" ] && "$APP_SUPPORT/bin/tailbridge" stop silent 2>/dev/null

to_trash "/Applications/TailBridge.app"
to_trash "$HOME/Applications/TailBridge.app"
PLUGDIR=$(defaults read com.ameba.SwiftBar PluginDirectory 2>/dev/null)
[ -n "$PLUGDIR" ] && [ -L "$PLUGDIR/tailbridge.10s.sh" ] && rm -f "$PLUGDIR/tailbridge.10s.sh" && echo "  removed menu bar plugin link"
if [ "$PLUGDIR" = "$APP_SUPPORT/swiftbar" ]; then        # SwiftBar pointed to our folder – reset it
  defaults delete com.ameba.SwiftBar PluginDirectory 2>/dev/null
  killall SwiftBar 2>/dev/null
  echo "  reset SwiftBar plugin folder"
fi
command -v brew >/dev/null && [ -L "$(brew --prefix)/bin/tailbridge" ] && rm -f "$(brew --prefix)/bin/tailbridge" && echo "  removed command line link"
to_trash "$APP_SUPPORT"

read -r -p "Also remove your settings (~/.config/tailbridge)? [y/N] " a
case "$a" in y|Y|j|J) to_trash "$CONF_DIR" ;; *) echo "  settings kept" ;; esac

echo ""
echo "Done. Not removed: Homebrew packages (brew uninstall socat qrencode swiftbar)"
echo "and network locations you created (System Settings → Network → … → Locations)."
