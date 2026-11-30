# Changelog

## 1.1.0

- New: **Keep running with the lid closed** (optional). The Mac stays awake only while the bridge runs, the display
  turns off when the lid closes, and sleep is restored on every stop (also after a crash or reboot).
  Optional "only on power adapter". Uses a one-time, narrowly scoped sudoers rule for `pmset disablesleep 0/1`.
- The background watchdog now always runs with the bridge (network checks still follow "auto-stop when leaving").
- `tailbridge doctor` checks the lid-closed permission and warns if sleep is disabled while the bridge is off.
- Uninstaller removes the permission again.
- Fixed: the fixed-IP network location broke Wi-Fi on every other network, and the menu didn't offer to switch back
  while there was no connection. TailBridge now switches back to "Automatic" by itself as soon as the fixed IP doesn't
  fit the network (also without any connection), and – optionally, on by default – switches to the fixed IP when you
  arrive on its network. Includes protection against switching back and forth, and respects manual choices.
- The network location switch is now always visible in the menu, even without a network.
- Fixed: on macOS' bash 3.2, a variable directly followed by a German quotation mark produced broken characters,
  which made SwiftBar hide the whole menu. All such spots are fixed, and a CI check prevents it from coming back.
- Networks are recognised more reliably: if the router's MAC address isn't known yet, TailBridge pings the router once.

## 1.0.0 – first public release

- One-click bridge from a service in your tailnet into the local network (menu bar, Dock app, command line)
- Menu bar with live status: connected devices, service online/offline, ping, direct or relay connection
- Safe by default: local subnet only, bound to the LAN address, confirmation on unknown networks,
  automatic stop when leaving the network
- Trusted networks with names, optional automatic start on trusted networks
- "Only allow this device" lock, auto-stop timer, QR code for phones and tablets
- Optional fixed IP per network (macOS network location) with Touch ID switching
- Settings menu, `tailbridge doctor` diagnostics, `tailbridge update`
- Notifications and Touch ID dialog with the TailBridge icon, German and English
- Installer with migration from the earlier "JellyfinBridge" scripts, uninstaller
