<p align="center">
  <img src="assets/AppIcon.png" width="128" alt="TailBridge icon">
</p>

<h1 align="center">TailBridge</h1>

<p align="center">
  <b>Watch your Tailscale-only Jellyfin on a TV that can't run Tailscale.</b><br>
  A one-click macOS menu bar app that bridges any service from your tailnet into the local network you're in – without exposing anything to the internet.
</p>

<p align="center">
  <a href="README.de.md">Deutsch</a> ·
  <a href="#installation">Install</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#security">Security</a>
</p>

---

## The problem

You run Jellyfin (or Plex, Home Assistant, Immich, …) at home and reach it safely through **Tailscale** – no open ports, nothing public.
Then you visit your parents, and their smart TV **can't install Tailscale**. Samsung, LG and many other TVs simply don't support it.

The usual answers are "buy a Raspberry Pi", "set up a subnet router" or "open a port to the internet".
**TailBridge** is the simpler one: your MacBook, which is already on your tailnet, acts as the bridge – with one click.

## How it works

```
  TV / console / guest phone         your Mac running TailBridge           your server at home
  (no Tailscale)                                                           (in your tailnet)

  http://192.168.1.50:8096  ── local Wi-Fi ──▶  192.168.1.50:8096  ── Tailscale ──▶  100.x.y.z:8096
```

TailBridge listens on your Mac's local address and forwards every connection through Tailscale to your server.
For the TV it looks like Jellyfin is running on your Mac. Nothing is reachable from the internet.

## Features

- **One click** – start/stop from the menu bar or the Dock app; the TV address is copied to the clipboard
- **Live status in the menu bar** – connected devices, server online/offline, ping and whether Tailscale runs *direct* or *via relay*
- **QR code** for phones and tablets on the same Wi-Fi
- **Safe by default** – only devices in the local subnet can connect, unknown networks need confirmation, and the bridge stops automatically when you leave the network
- **Trusted networks** with names – and optional **auto-start** when you arrive (e.g. at your parents')
- **"Only allow this device"** – lock the bridge to your TV with one click
- **Keeps running with the lid closed** (optional) – the display turns off, the bridge keeps going; sleep is allowed again as soon as the bridge stops
- **Auto-stop timer** – 1–4 hours
- **Fixed IP for one network** (optional) – your TV always finds the Mac at the same address; TailBridge warns you if the profile is still active somewhere else
- **Touch ID** for switching network profiles
- **Settings right in the menu**, `tailbridge doctor` diagnostics and `tailbridge update`
- **Notifications** with its own icon, **German and English** (follows your system language)
- **Works with any TCP service** in your tailnet, not just Jellyfin

## Requirements

- macOS 13 Ventura or later (Apple silicon or Intel)
- [Tailscale](https://tailscale.com/download) on the Mac and on your server
- [Homebrew](https://brew.sh) – the installer uses it for `socat`, `qrencode` and [SwiftBar](https://swiftbar.app)

## Installation

```bash
git clone https://github.com/Tyaaz-dev/TailBridge.git
cd TailBridge
./install.sh
```

Or simply double-click **`Install-TailBridge.command`** in Finder.

The installer asks for the address of your service in your tailnet (e.g. `100.101.102.103:8096`) – you can also set it later from the menu.

It installs:

| What | Where |
|---|---|
| Scripts, icons, helpers | `~/Library/Application Support/TailBridge` |
| App (one click on/off) | `/Applications/TailBridge.app` |
| Menu bar plugin | SwiftBar plugin folder |
| Command line tool | `tailbridge` (in your Homebrew `bin`) |
| Settings | `~/.config/tailbridge/config` |

**Optional:** enable Touch ID for admin prompts once (Apple's built-in way, survives updates):

```bash
sed "s/^#auth/auth/" /etc/pam.d/sudo_local.template | sudo tee /etc/pam.d/sudo_local
```

## Usage

1. Connect your Mac to the Wi-Fi of the place you're visiting.
2. Click the bridge icon in the menu bar → **Start bridge**. The first time on a new network, TailBridge asks whether you trust it.
3. In the Jellyfin app on the TV, enter the address shown (it's on your clipboard, e.g. `http://192.168.1.50:8096`).
4. Done. Stop it from the menu, set an auto-stop timer, or simply leave – TailBridge stops by itself.

> **Tip:** Use **Network → Set up a fixed IP for this network** once. Your Mac then always gets the same address there, and the TV remembers the server for good.
> TailBridge switches to that fixed IP by itself when you arrive, and back to "Automatic" everywhere else – a fixed IP would break Wi-Fi on other networks.
> Turn on **Settings → Start automatically on trusted networks**, and the bridge is ready as soon as you open your Mac there.

### Command line

```text
tailbridge                 toggle the bridge
tailbridge start | stop    start / stop
tailbridge status          show status
tailbridge doctor          check everything (paste the output into bug reports)
tailbridge target          change the target service
tailbridge timer 120       stop automatically after 120 minutes
tailbridge lock 10.0.0.55  only allow this device
tailbridge trust           trust the current network
tailbridge update          update a git installation
tailbridge help            all commands
```

## Security

TailBridge makes one service from your tailnet reachable for **devices on the local network you're in**. Please keep in mind:

- Only start it on networks you trust (family, friends) – **not in cafés, hotels or other public Wi-Fi**.
  TailBridge asks before starting on a network you haven't marked as trusted.
- With `LAN_ONLY=1` (default) the bridge only listens on your local address and only accepts devices from the local subnet.
- It stops automatically when your Mac leaves the network (`AUTO_STOP_ON_LEAVE=1`).
- The service's own login still protects it – use strong passwords.
- Nothing is opened to the internet, and Tailscale's encryption covers the way from your Mac to your server.

## Your own icons

Put `AppIcon.icns`, `menubar-on.png` and `menubar-off.png` (36×36 px template images, 144 dpi) into a `custom-icons/` folder next to `install.sh` – or into `~/.config/tailbridge/icons/` – and run `./install.sh` again. The folder is ignored by git.

## Lid closed

macOS can only keep the whole Mac awake, not a single app. With **Settings → Keep running with the lid closed**, TailBridge
disables lid-close sleep (`pmset disablesleep`) **only while the bridge runs**, turns the display off when you close the lid,
and switches sleep back on with every stop – manual, timer, leaving the network or a crash. Optionally only on the power adapter.

The first time, TailBridge asks for a one-time permission: a file `/etc/sudoers.d/tailbridge` that allows exactly
`pmset -a disablesleep 0` and `pmset -a disablesleep 1` without a password – nothing else. `./uninstall.sh` removes it.

## Settings

Everything can be changed in the menu under **Settings**: service name, target, port, behaviour (local network only, auto-stop, auto-start), language and your trusted networks.
They are stored in `~/.config/tailbridge/config` – see [`config.example`](config.example) for every option.

## Troubleshooting

| Problem | Solution |
|---|---|
| Anything | Run `tailbridge doctor` (or menu → Settings → Run diagnostics) – it checks everything and tells you what to fix. |
| "*Service is not reachable*" | Check that Tailscale is connected and the target port is right (`nc -vz 100.x.y.z 8096`). On ZimaOS, CasaOS & co. apps often use a different port. |
| TV can't connect | TV and Mac must be on the same network – guest Wi-Fi usually isolates devices. |
| Playback is slow | Check the menu: "via relay" means Tailscale couldn't connect directly. Also your home **upload** limits remote streaming – lower the bitrate in the Jellyfin app. |
| No notifications | System Settings → Notifications → TailBridge → allow. |
| Menu bar icon missing | Open SwiftBar and make sure its plugin folder contains `tailbridge.10s.sh`. |

## Updating

If you installed from a git clone: menu → **Settings → Check for updates**, or `tailbridge update`.
Otherwise download the new version and run `./install.sh` again – your settings are kept.

## Uninstall

```bash
./uninstall.sh
```

Moves everything TailBridge installed to the Trash. Homebrew packages and network locations are left untouched.

## License

[MIT](LICENSE)

---

<sub>TailBridge is an independent project and is not affiliated with Tailscale Inc. or the Jellyfin project. "Tailscale" and "Jellyfin" are trademarks of their respective owners.</sub>
