#!/bin/bash
# <xbar.title>TailBridge</xbar.title>
# <xbar.version>1.1.0</xbar.version>
# <xbar.desc>Bridge a service from your Tailscale network into the local network</xbar.desc>
# <xbar.dependencies>socat, tailscale</xbar.dependencies>
# <swiftbar.hideAbout>true</swiftbar.hideAbout>
# <swiftbar.hideRunInTerminal>true</swiftbar.hideRunInTerminal>
# <swiftbar.hideLastUpdated>true</swiftbar.hideLastUpdated>
# <swiftbar.hideDisablePlugin>true</swiftbar.hideDisablePlugin>
# <swiftbar.refreshOnOpen>true</swiftbar.refreshOnOpen>

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
APP_SUPPORT="$HOME/Library/Application Support/TailBridge"
CORE="$(command -v tailbridge 2>/dev/null)"            # symlink without spaces (installed by install.sh)
[ -n "$CORE" ] || CORE="$APP_SUPPORT/bin/tailbridge"
ASSETS="$APP_SUPPORT/assets"
CONF="$HOME/.config/tailbridge/config"
STATE="/tmp/tailbridge-$(id -u)"; mkdir -p "$STATE"
TS="/Applications/Tailscale.app/Contents/MacOS/Tailscale"
[ -x "$TS" ] || TS="$(command -v tailscale 2>/dev/null)"
GREEN="#34C759"; GRAY="#8E8E93"; ORANGE="#FF9F0A"; RED="#FF453A"
VERSION=$(awk -F'"' '/^VERSION=/{print $2; exit}' "$APP_SUPPORT/bin/tailbridge" 2>/dev/null)

SERVICE_NAME="Jellyfin"; TARGET=""; LISTEN_PORT=""; LAN_ONLY=1; AUTO_STOP_ON_LEAVE=1; AUTO_START=0; KEEP_AWAKE_LID=0; AWAKE_ONLY_ON_POWER=0
TRUSTED_NETWORKS=""; NETWORK_NAMES=""; FIXED_LOCATION=""; FIXED_IP=""; FIXED_NETWORK=""; HOME_LOCATION="Automatic"; AUTO_LOCATION=1; LANGUAGE=""
[ -f "$CONF" ] && . "$CONF"

LANG_DE=0
case "$(defaults read -g AppleLanguages 2>/dev/null | sed -n 2p)" in *\"de*) LANG_DE=1 ;; esac
case "$LANGUAGE" in de) LANG_DE=1 ;; en) LANG_DE=0 ;; esac
L() { if [ "$LANG_DE" = 1 ]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }

# Menu item that runs a TailBridge command:  act "Title" command [arg1] [arg2] [sf-symbol] [extra params]
act() { echo "$1 | bash=\"$CORE\" ${2:+param1=$2} ${3:+param2=$3} ${4:+param3=$4} terminal=false refresh=true ${5:+sfimage=$5} $6"; }
chk() { [ "$1" = "$2" ] && echo "checked=true" || echo "checked=false"; }
net_name() { printf '%s' "$NETWORK_NAMES" | tr ';' '\n' | awk -F'|' -v m="$1" '$1==m{print $2; exit}'; }

# ---------------------------------------------------------------- cheap status (every refresh)
HOST="${TARGET%:*}"
case "$TARGET" in *:*) RPORT="${TARGET##*:}" ;; *) RPORT=8096 ;; esac
LPORT="${LISTEN_PORT:-$RPORT}"
RUNNING=0; pgrep -f "socat TCP-LISTEN:${LPORT}," >/dev/null && RUNNING=1
LOCK=""; [ "$RUNNING" -eq 1 ] && [ -f "$STATE/lock" ] && LOCK=$(cat "$STATE/lock")
# safety net: never leave the Mac sleepless when the bridge is not running (e.g. after a crash or reboot)
AWAKE=0; [ -f "$HOME/.config/tailbridge/awake-active" ] && AWAKE=1
if [ "$AWAKE" -eq 1 ] && [ "$RUNNING" -eq 0 ]; then "$CORE" _awake-off >/dev/null 2>&1 & AWAKE=0; fi

IFC=$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')
case "$IFC" in en*) ;; *) IFC=""; for n in 0 1 2 3 4 5 6 7 8; do ipconfig getifaddr "en$n" >/dev/null 2>&1 && { IFC="en$n"; break; }; done ;; esac
MYIP=""; [ -n "$IFC" ] && MYIP=$(ipconfig getifaddr "$IFC" 2>/dev/null)
URL="http://${MYIP:-?}:${LPORT}"
GW=""; [ -n "$IFC" ] && GW=$(route -n get -ifscope "$IFC" default 2>/dev/null | awk '/gateway:/{print $2}')
[ -n "$GW" ] || GW=$(route -n get default 2>/dev/null | awk '/gateway:/{print $2}')
NET=""; if [ -n "$GW" ]; then
  NET=$(arp -n "$GW" 2>/dev/null | awk '/ at /{print $4}')
  case "$NET" in ""|*incomplete*) ping -c 1 -t 1 "$GW" >/dev/null 2>&1; NET=$(arp -n "$GW" 2>/dev/null | awk '/ at /{print $4}') ;; esac
  case "$NET" in ""|*incomplete*) NET="$GW" ;; esac
fi
TRUSTED=0; [ -n "$NET" ] && case " $TRUSTED_NETWORKS " in *" $NET "*) TRUSTED=1 ;; esac
NETNAME=$(net_name "$NET")
CURLOC=$(networksetup -getcurrentlocation 2>/dev/null)
ON_FIXED_NET=0; [ -n "$FIXED_NETWORK" ] && [ "$NET" = "$FIXED_NETWORK" ] && ON_FIXED_NET=1
HAVE_FIXED_LOC=0; [ -n "$FIXED_LOCATION" ] && networksetup -listlocations 2>/dev/null | grep -qxF "$FIXED_LOCATION" && HAVE_FIXED_LOC=1
WRONG_LOC=0; [ "$HAVE_FIXED_LOC" -eq 1 ] && [ "$CURLOC" = "$FIXED_LOCATION" ] && [ "$ON_FIXED_NET" -eq 0 ] && WRONG_LOC=1

# ---------------------------------------------------------------- automatic network location
# A fixed IP only fits one network. Elsewhere it breaks Wi-Fi, so TailBridge switches back to
# "Automatic" by itself (always). With AUTO_LOCATION=1 it also switches to the fixed IP on that network.
# Waits until the situation is stable, and never right after a switch (Wi-Fi needs time to reconnect).
if [ "$HAVE_FIXED_LOC" -eq 1 ] && [ -n "$FIXED_NETWORK" ]; then
  NOW=$(date +%s); LAST_SW=$(cat "$STATE/loc-switched-at" 2>/dev/null || echo 0)
  MANUAL=$(cat "$STATE/loc-manual" 2>/dev/null)
  [ -n "$MANUAL" ] && [ -n "$NET" ] && [ "$MANUAL" != "$NET" ] && rm -f "$STATE/loc-manual" && MANUAL=""
  since() { [ -f "$STATE/$1" ] || echo "$NOW" > "$STATE/$1"; echo $(( NOW - $(cat "$STATE/$1") )); }
  if [ "$WRONG_LOC" -eq 1 ]; then
    if [ $(( NOW - LAST_SW )) -ge 45 ] && [ "$(since loc-wrong-since)" -ge 30 ]; then
      rm -f "$STATE/loc-wrong-since"; ( "$CORE" _loc-auto home >/dev/null 2>&1 & )
    fi
  else
    rm -f "$STATE/loc-wrong-since"
  fi
  if [ "$AUTO_LOCATION" = 1 ] && [ "$CURLOC" != "$FIXED_LOCATION" ] && [ "$ON_FIXED_NET" -eq 1 ] && [ "$MANUAL" != "$NET" ]; then
    if [ $(( NOW - LAST_SW )) -ge 45 ] && [ "$(since loc-right-since)" -ge 15 ]; then
      rm -f "$STATE/loc-right-since"; ( "$CORE" _loc-auto fixed >/dev/null 2>&1 & )
    fi
  else
    rm -f "$STATE/loc-right-since"
  fi
fi

CLIENTS=""
if [ "$RUNNING" -eq 1 ]; then
  CLIENTS=$(lsof -nP -iTCP:"$LPORT" -sTCP:ESTABLISHED 2>/dev/null \
    | awk -v p=":$LPORT->" 'NR>1 && index($9,p){split($9,a,"->"); sub(/:[0-9]+$/,"",a[2]); print a[2]}' | sort -u)
fi
NCLIENTS=0; [ -n "$CLIENTS" ] && NCLIENTS=$(printf '%s\n' "$CLIENTS" | wc -l | tr -d ' ')

# ---------------------------------------------------------------- expensive status (cached while idle)
# Fresh every 10 s while the bridge runs or when the menu is opened, otherwise at most once a minute.
CACHE="$STATE/plugin-cache"; FRESH=1
if [ "$RUNNING" -eq 0 ] && [ "${SWIFTBAR_PLUGIN_REFRESH_REASON:-}" != "MenuOpen" ] && [ -f "$CACHE" ]; then
  AGE=$(( $(date +%s) - $(stat -f %m "$CACHE" 2>/dev/null || echo 0) ))
  [ "$AGE" -lt 60 ] && grep -q "^C_TARGET=\"$TARGET\"$" "$CACHE" && FRESH=0
fi
if [ "$FRESH" -eq 1 ]; then
  TS_OK=0; [ -n "$TS" ] && "$TS" status >/dev/null 2>&1 && TS_OK=1
  SVC_OK=0; SVC_NAME=""; SVC_INFO=""
  if [ -n "$TARGET" ]; then
    [ "$TS_OK" -eq 1 ] && SVC_NAME=$("$TS" status 2>/dev/null | awk -v ip="$HOST" '$1==ip{print $2; exit}')
    if nc -z -G 1 "$HOST" "$RPORT" >/dev/null 2>&1; then
      SVC_OK=1
      if [ "$TS_OK" -eq 1 ]; then
        P=$("$TS" ping -c 1 --timeout 2s "$HOST" 2>/dev/null | grep -m1 pong)
        MS=$(printf '%s' "$P" | grep -oE 'in [0-9.]+ ?ms' | grep -oE '[0-9.]+')
        [ -n "$MS" ] && SVC_INFO=" · ${MS%.*} ms"
        case "$P" in *DERP*) SVC_INFO="$SVC_INFO · $(L 'über Relay (langsamer)' 'via relay (slower)')" ;; "") ;; *) SVC_INFO="$SVC_INFO · $(L direkt direct)" ;; esac
      fi
    fi
  fi
  printf 'C_TARGET="%s"\nTS_OK="%s"\nSVC_OK="%s"\nSVC_NAME="%s"\nSVC_INFO="%s"\n' "$TARGET" "$TS_OK" "$SVC_OK" "$SVC_NAME" "$SVC_INFO" > "$CACHE"
else
  . "$CACHE"
fi

# ---------------------------------------------------------------- auto-start (opt-in)
# Starts on trusted networks – unless you stopped the bridge yourself on this network.
# Failed attempts are retried after 5 minutes.
if [ "$AUTO_START" = 1 ] && [ "$RUNNING" -eq 0 ] && [ "$TRUSTED" -eq 1 ] && [ -n "$TARGET" ] && [ -n "$MYIP" ]; then
  MS_NET=$(cat "$STATE/manual-stop" 2>/dev/null)
  [ -n "$MS_NET" ] && [ "$MS_NET" != "$NET" ] && rm -f "$STATE/manual-stop" && MS_NET=""
  FAIL_AGE=999; [ -f "$STATE/autostart-fail" ] && FAIL_AGE=$(( $(date +%s) - $(stat -f %m "$STATE/autostart-fail" 2>/dev/null || echo 0) ))
  if [ -z "$MS_NET" ] && [ "$FAIL_AGE" -ge 300 ] && [ ! -f "$STATE/autostart-busy" ]; then
    touch "$STATE/autostart-busy"
    ( if "$CORE" start auto >/dev/null 2>&1 && pgrep -f "socat TCP-LISTEN:${LPORT}," >/dev/null; then rm -f "$STATE/autostart-fail"
      else touch "$STATE/autostart-fail"; fi
      rm -f "$STATE/autostart-busy"
      open -g "swiftbar://refreshplugin?name=tailbridge" 2>/dev/null ) >/dev/null 2>&1 &
  fi
fi

# ---------------------------------------------------------------- menu bar icon
icon() { [ -f "$ASSETS/$1" ] && base64 < "$ASSETS/$1" | tr -d '\n'; }
if [ "$RUNNING" -eq 1 ]; then I=$(icon menubar-on.png); else I=$(icon menubar-off.png); fi
TITLE=" "; [ "$RUNNING" -eq 1 ] && [ "$NCLIENTS" -gt 0 ] && TITLE="$NCLIENTS"
if [ -n "$I" ]; then echo "$TITLE | templateImage=$I size=11"
elif [ "$RUNNING" -eq 1 ]; then echo "$TITLE | sfimage=play.tv sfsize=13"
else echo "$TITLE | sfimage=tv sfsize=13"; fi
echo "---"

# ---------------------------------------------------------------- header
if [ "$RUNNING" -eq 1 ]; then
  SINCE=""
  if [ -f "$STATE/started" ]; then
    S=$(cat "$STATE/started"); D=$(( $(date +%s) - S )); H=$(( D / 3600 )); M=$(( (D % 3600) / 60 ))
    if [ "$H" -gt 0 ]; then DUR="$H h $M min"; else DUR="$M min"; fi
    SINCE=" · $(L seit since) $(date -r "$S" +%H:%M) ($DUR)"
  fi
  echo "$(L 'Brücke läuft' 'Bridge running')$SINCE | sfimage=circle.fill sfcolor=$GREEN"
elif [ -f "$STATE/autostart-busy" ]; then
  echo "$(L 'Brücke startet automatisch …' 'Bridge starting automatically …') | sfimage=circle.dotted sfcolor=$ORANGE"
else
  echo "$(L 'Brücke ist aus' 'Bridge is off') | sfimage=circle sfcolor=$GRAY"
fi
echo "---"

# ---------------------------------------------------------------- hints
if [ "$HAVE_FIXED_LOC" -eq 1 ]; then
  if [ "$WRONG_LOC" -eq 1 ]; then
    echo "$(L "Feste IP ($FIXED_LOCATION) passt nicht zu diesem Netz" "Fixed IP ($FIXED_LOCATION) doesn't fit this network") | sfimage=exclamationmark.triangle.fill sfcolor=$ORANGE"
    echo "-- $(L 'TailBridge wechselt gleich automatisch zurück.' 'TailBridge switches back automatically in a moment.') | size=11 color=$GRAY"
    act "-- $(L 'Jetzt zu „Automatisch“ wechseln' 'Switch to "Automatic" now')" _loc-auto home "" house
    echo "---"
  elif [ "$CURLOC" != "$FIXED_LOCATION" ] && [ "$ON_FIXED_NET" -eq 1 ] && [ "$AUTO_LOCATION" != 1 ]; then
    act "$(L "Feste IP aktivieren ($FIXED_IP)" "Activate fixed IP ($FIXED_IP)")" location fixed "" pin.fill "sfcolor=$ORANGE"
    echo "---"
  fi
fi
if [ "$TS_OK" -eq 0 ]; then
  echo "$(L 'Tailscale ist nicht verbunden' 'Tailscale is not connected') | sfimage=network.slash sfcolor=$RED"
  act "-- $(L 'Tailscale verbinden' 'Connect Tailscale')" tailscale-up "" "" bolt.horizontal.circle
  echo "---"
fi

# ---------------------------------------------------------------- main action
if [ -z "$TARGET" ]; then
  act "$(L 'Ziel einrichten …' 'Set up target …')" target "" "" plus.circle.fill
elif [ "$RUNNING" -eq 1 ]; then
  act "$(L 'Brücke stoppen' 'Stop bridge')" stop quiet "" stop.circle.fill
else
  act "$(L 'Brücke starten' 'Start bridge')" start quiet "" play.circle.fill
fi
echo "---"

# ---------------------------------------------------------------- while running
if [ "$RUNNING" -eq 1 ]; then
  echo "$(L 'Adresse für den Fernseher' 'Address for your TV') | sfimage=tv size=11 color=$GRAY"
  act "$URL" copy "" "" doc.on.doc
  if command -v qrencode >/dev/null; then
    QR=$(qrencode -t PNG -s 5 -m 2 -o - "$URL" 2>/dev/null | base64 | tr -d '\n')
    if [ -n "$QR" ]; then
      echo "$(L 'QR-Code fürs Handy/Tablet' 'QR code for phones/tablets') | sfimage=qrcode"
      echo "-- | image=$QR"
      echo "-- $(L 'Mit der Kamera scannen (im selben WLAN)' 'Scan with the camera (same Wi-Fi)') | size=11 color=$GRAY"
    fi
  fi

  if [ -n "$LOCK" ]; then
    echo "$(L "Nur $LOCK erlaubt" "Only $LOCK allowed") | sfimage=lock.fill sfcolor=$ORANGE"
    act "-- $(L 'Sperre aufheben (ganzes Netzwerk erlauben)' 'Remove lock (allow whole network)')" unlock "" "" lock.open
  fi
  if [ "$NCLIENTS" -gt 0 ]; then
    if [ "$NCLIENTS" -eq 1 ]; then LBL="$(L '1 Gerät verbunden' '1 device connected')"; else LBL="$NCLIENTS $(L 'Geräte verbunden' 'devices connected')"; fi
    echo "$LBL | sfimage=person.2.fill sfcolor=$GREEN"
    printf '%s\n' "$CLIENTS" | while read -r c; do
      echo "-- $c | sfimage=wifi"
      [ -z "$LOCK" ] && act "---- $(L 'Nur dieses Gerät erlauben' 'Only allow this device')" lock "$c" "" lock
    done
  else
    echo "$(L 'Noch kein Gerät verbunden' 'No device connected yet') | sfimage=person.2 sfcolor=$GRAY"
  fi

  if [ "$KEEP_AWAKE_LID" = 1 ]; then
    if [ "$AWAKE" -eq 1 ]; then
      echo "$(L 'Läuft auch bei zugeklapptem Mac weiter' 'Keeps running with the lid closed') | sfimage=laptopcomputer sfcolor=$GREEN"
    else
      echo "$(L 'Deckel zu = Ruhezustand (nur am Netzteil wach)' 'Lid closed = sleep (awake only on power)') | sfimage=laptopcomputer sfcolor=$GRAY"
    fi
  fi
  if [ -f "$STATE/timer" ]; then
    END=$(awk '{print $2}' "$STATE/timer")
    echo "$(L "Auto-Stopp um $(date -r "$END" +%H:%M)" "Auto-stop at $(date -r "$END" +%H:%M)") | sfimage=timer sfcolor=$ORANGE"
    act "-- $(L 'Auto-Stopp abbrechen' 'Cancel auto-stop')" timer-off "" "" xmark.circle
  else
    echo "$(L 'Auto-Stopp' 'Auto-stop') | sfimage=timer"
  fi
  act "-- $(L 'in 1 Stunde' 'in 1 hour')" timer 60
  act "-- $(L 'in 2 Stunden' 'in 2 hours')" timer 120
  act "-- $(L 'in 3 Stunden' 'in 3 hours')" timer 180
  act "-- $(L 'in 4 Stunden' 'in 4 hours')" timer 240
  echo "---"
fi

# ---------------------------------------------------------------- service
if [ -n "$TARGET" ]; then
  WHO="${SVC_NAME:-$HOST}"
  if [ "$SVC_OK" = 1 ]; then echo "$SERVICE_NAME ($WHO): online$SVC_INFO | sfimage=server.rack sfcolor=$GREEN"
  else echo "$SERVICE_NAME ($WHO): $(L 'nicht erreichbar' 'unreachable') | sfimage=server.rack sfcolor=$RED"; fi
  echo "-- $TARGET | size=11 color=$GRAY"
  echo "-- $(L "$SERVICE_NAME im Browser öffnen" "Open $SERVICE_NAME in browser") | href=http://$HOST:$RPORT sfimage=safari"
fi

# ---------------------------------------------------------------- network
if [ -z "$NET" ]; then
  echo "$(L 'Kein Netzwerk' 'No network') | sfimage=wifi.slash sfcolor=$GRAY"
elif [ "$TRUSTED" -eq 1 ]; then
  echo "${NETNAME:-$(L 'Netzwerk' 'Network')} · $(L 'vertrauenswürdig' 'trusted') | sfimage=checkmark.shield sfcolor=$GREEN"
else
  echo "$(L 'Unbekanntes Netzwerk' 'Unknown network') | sfimage=shield sfcolor=$GRAY"
fi
if [ -n "$NET" ]; then
  echo "-- $(L 'Router' 'Router') $GW · $(L 'dein Mac' 'your Mac') ${MYIP:-–} | size=11 color=$GRAY"
  if [ "$TRUSTED" -eq 1 ]; then
    act "-- $(L 'Umbenennen …' 'Rename …')" rename-network "$NET" "" pencil
    act "-- $(L 'Diesem Netzwerk nicht mehr vertrauen' 'Stop trusting this network')" untrust "" "" xmark.shield
  else
    act "-- $(L 'Diesem Netzwerk vertrauen …' 'Trust this network …')" trust "" "" checkmark.shield
  fi
  if [ "$HAVE_FIXED_LOC" -eq 0 ]; then
    echo "-----"
    act "-- $(L 'Feste IP für dieses Netzwerk einrichten …' 'Set up a fixed IP for this network …')" fixed-ip-setup "" "" pin
  fi
fi
if [ "$HAVE_FIXED_LOC" -eq 1 ]; then
  if [ "$CURLOC" = "$FIXED_LOCATION" ]; then PL="$FIXED_LOCATION ($FIXED_IP)"; else PL="$(L 'Automatisch' 'Automatic')"; fi
  echo "$(L 'Netzwerkprofil' 'Network location'): $PL | sfimage=pin"
  echo "-- $(L 'Automatisch' 'Automatic') | bash=\"$CORE\" param1=location param2=home terminal=false refresh=true $(chk "$CURLOC" "$HOME_LOCATION")"
  echo "-- $FIXED_LOCATION · $(L 'feste IP' 'fixed IP') $FIXED_IP | bash=\"$CORE\" param1=location param2=fixed terminal=false refresh=true $(chk "$CURLOC" "$FIXED_LOCATION")"
  echo "-----"
  act "-- $(L 'Automatisch wechseln' 'Switch automatically')" toggle-setting AUTO_LOCATION "" "" "$(chk "$AUTO_LOCATION" 1)"
  echo "-- $(L "„${FIXED_LOCATION}“ im passenden Netzwerk, sonst „Automatisch“" "\"$FIXED_LOCATION\" on its network, \"Automatic\" elsewhere") | size=11 color=$GRAY"
  act "-- $(L 'Feste IP neu einrichten …' 'Set up fixed IP again …')" fixed-ip-setup "" "" pin
fi
echo "---"

# ---------------------------------------------------------------- settings
echo "$(L 'Einstellungen' 'Settings') | sfimage=gearshape"
echo "-- $(L 'Dienst' 'Service') | size=11 color=$GRAY"
act "-- $(L 'Name' 'Name'): $SERVICE_NAME …" set-name "" "" tag
act "-- $(L 'Ziel' 'Target'): ${TARGET:-$(L 'nicht gesetzt' 'not set')} …" target "" "" scope
act "-- $(L 'Port auf diesem Mac' 'Port on this Mac'): $LPORT …" set-port "" "" number
echo "-----"
echo "-- $(L 'Verhalten' 'Behaviour') | size=11 color=$GRAY"
act "-- $(L 'Nur lokales Netzwerk erlauben' 'Allow local network only')" toggle-setting LAN_ONLY "" "" "$(chk "$LAN_ONLY" 1)"
act "-- $(L 'Automatisch stoppen beim Verlassen' 'Stop automatically when leaving')" toggle-setting AUTO_STOP_ON_LEAVE "" "" "$(chk "$AUTO_STOP_ON_LEAVE" 1)"
act "-- $(L 'Automatisch starten in vertrauten Netzwerken' 'Start automatically on trusted networks')" toggle-setting AUTO_START "" "" "$(chk "$AUTO_START" 1)"
act "-- $(L 'Weiterlaufen bei zugeklapptem Mac' 'Keep running with the lid closed')" toggle-setting KEEP_AWAKE_LID "" "" "$(chk "$KEEP_AWAKE_LID" 1)"
[ "$KEEP_AWAKE_LID" = 1 ] && act "-- $(L '   … nur am Netzteil' '   … only on power adapter')" toggle-setting AWAKE_ONLY_ON_POWER "" "" "$(chk "$AWAKE_ONLY_ON_POWER" 1)"
echo "-----"
echo "-- $(L 'Sprache' 'Language') | sfimage=globe"
act "---- $(L 'Automatisch (System)' 'Automatic (system)')" language auto "" "" "$(chk "$LANGUAGE" "")"
act "---- Deutsch" language de "" "" "$(chk "$LANGUAGE" de)"
act "---- English" language en "" "" "$(chk "$LANGUAGE" en)"
NTRUST=0; for x in $TRUSTED_NETWORKS; do NTRUST=$((NTRUST + 1)); done
echo "-- $(L 'Vertrauenswürdige Netzwerke' 'Trusted networks') ($NTRUST) | sfimage=checkmark.shield"
if [ "$NTRUST" -eq 0 ]; then
  echo "---- $(L 'Noch keine' 'None yet') | size=11 color=$GRAY"
else
  for x in $TRUSTED_NETWORKS; do
    N=$(net_name "$x"); [ -n "$N" ] || N="$x"
    [ "$x" = "$NET" ] && N="$N ($(L 'aktuell' 'current'))"
    echo "---- $N | sfimage=wifi"
    act "------ $(L 'Umbenennen …' 'Rename …')" rename-network "$x" "" pencil
    act "------ $(L 'Vergessen' 'Forget')" forget-network "$x" "" trash
  done
fi
echo "-----"
echo "-- $(L 'Diagnose ausführen' 'Run diagnostics') | bash=\"$CORE\" param1=doctor terminal=true sfimage=stethoscope"
echo "-- $(L 'Nach Updates suchen' 'Check for updates') | bash=\"$CORE\" param1=update terminal=true sfimage=arrow.down.circle"
echo "-- $(L 'Konfigurationsdatei öffnen' 'Open configuration file') | bash=/usr/bin/open param1=-t param2=\"$CONF\" terminal=false sfimage=doc.text"
echo "-- TailBridge ${VERSION:-} | size=11 color=$GRAY href=https://github.com/Tyaaz-dev/TailBridge"
