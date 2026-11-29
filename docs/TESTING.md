# Release test checklist

Run through this on a real Mac before tagging a release.

## Install
- [ ] `./install.sh` finishes without errors; the bridge icon appears in the menu bar
- [ ] `tailbridge doctor` shows no problems (apart from optional items)
- [ ] TailBridge.app, notifications and the Touch ID dialog show the TailBridge icon

## Basics
- [ ] Menu → Start bridge: notification with the TV address, address is on the clipboard
- [ ] A phone/TV on the same network can open the address; the menu shows "1 device connected"
- [ ] Menu → Stop bridge: the address no longer works
- [ ] Dock app: one click starts (dialog), next click stops

## Security
- [ ] On an untrusted network, starting asks first ("Just this once" / "Trust & start")
- [ ] A device in a different subnet (e.g. guest Wi-Fi) cannot connect
- [ ] Leave the network while the bridge runs → it stops within ~30 s with a notification
- [ ] "Only allow this device": a second device can no longer connect; "Remove lock" allows it again

## Settings
- [ ] Toggles (local network only, auto-stop, auto-start) show and keep their checkmark
- [ ] Change name, target and port; a running bridge restarts with the new values
- [ ] Language: Deutsch / English / automatic switches menu and dialogs
- [ ] Rename and forget a trusted network

## Fixed IP & auto-start
- [ ] "Set up a fixed IP for this network" creates the location and switches to it
- [ ] Switching locations asks for Touch ID; the running bridge rebinds to the new address
- [ ] With the fixed-IP location active on another network, the menu shows the warning
- [ ] Auto-start on: arriving on a trusted network starts the bridge; after stopping it manually it stays off

## Other
- [ ] Auto-stop timer stops the bridge at the shown time
- [ ] `tailbridge update` works in a git clone
- [ ] `./uninstall.sh` removes everything and resets the SwiftBar folder if it pointed to TailBridge
