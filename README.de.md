<p align="center">
  <img src="assets/AppIcon.png" width="128" alt="TailBridge Icon">
</p>

<h1 align="center">TailBridge</h1>

<p align="center">
  <b>Dein Jellyfin über Tailscale – auch auf Fernsehern ohne Tailscale.</b><br>
  Eine Mac-App für die Menüleiste, die mit einem Klick einen Dienst aus deinem Tailnet ins lokale Netzwerk bringt – ohne irgendetwas ins Internet zu stellen.
</p>

<p align="center"><a href="README.md">English</a></p>

---

## Das Problem

Du betreibst zuhause Jellyfin (oder Plex, Home Assistant, Immich …) und erreichst es sicher über **Tailscale**. Bei deinen Eltern kann der Smart-TV aber **kein Tailscale installieren**.
TailBridge nutzt deinen MacBook als Brücke: Der Fernseher verbindet sich mit dem Mac, der Mac leitet alles über Tailscale an deinen Server weiter.

```
  Fernseher (ohne Tailscale)          dein Mac mit TailBridge              dein Server zuhause

  http://192.168.1.50:8096  ── WLAN ──▶  192.168.1.50:8096  ── Tailscale ──▶  100.x.y.z:8096
```

## Funktionen

- **Ein Klick** zum Starten/Stoppen – über die Menüleiste oder die Dock-App, die Adresse landet in der Zwischenablage
- **Live-Status**: verbundene Geräte, Server online, Ping, direkte Verbindung oder Relay
- **QR-Code** für Handys und Tablets im selben WLAN
- **Sicher**: nur Geräte im lokalen Netz, unbekannte Netzwerke müssen bestätigt werden, automatischer Stopp beim Verlassen des Netzwerks
- **Vertrauenswürdige Netzwerke** mit Namen und optionalem **Auto-Start**, sobald du z. B. bei deinen Eltern ankommst
- **„Nur dieses Gerät erlauben“** – die Brücke mit einem Klick auf den Fernseher beschränken
- **Läuft bei zugeklapptem Mac weiter** (optional) – Display aus, Brücke läuft; der Ruhezustand ist wieder erlaubt, sobald die Brücke stoppt
- **Auto-Stopp** nach 1–4 Stunden
- **Feste IP** für ein Netzwerk (z. B. bei den Eltern) – TailBridge schaltet dort automatisch darauf um und überall sonst zurück auf „Automatisch“
- **Einstellungen direkt im Menü**, Diagnose mit `tailbridge doctor`, Updates mit `tailbridge update`
- **Touch ID**, **Mitteilungen mit eigenem Icon**, **Deutsch und Englisch**
- Funktioniert mit **jedem TCP-Dienst** im Tailnet

## Installation

Voraussetzungen: macOS 13 oder neuer, [Tailscale](https://tailscale.com/download), [Homebrew](https://brew.sh).

```bash
git clone https://github.com/Tyaaz-dev/TailBridge.git
cd TailBridge
./install.sh
```

Oder einfach **`Install-TailBridge.command`** im Finder doppelklicken.

Optional – Touch ID für Admin-Abfragen freischalten:

```bash
sed "s/^#auth/auth/" /etc/pam.d/sudo_local.template | sudo tee /etc/pam.d/sudo_local
```

## Benutzung

1. Mac mit dem WLAN vor Ort verbinden.
2. Menüleisten-Symbol → **Brücke starten**. Beim ersten Mal fragt TailBridge, ob du dem Netzwerk vertraust.
3. In der Jellyfin-App am Fernseher die angezeigte Adresse eingeben (steht in der Zwischenablage).
4. Fertig. Stoppen über das Menü, per Auto-Stopp – oder einfach gehen: TailBridge stoppt von selbst.

## Sicherheit

Starte die Brücke nur in Netzwerken, denen du vertraust (Familie, Freunde) – **nicht im Café oder Hotel**. Alle Geräte in diesem Netzwerk können den Dienst erreichen; dessen Anmeldung schützt ihn weiterhin. Ins Internet wird nichts freigegeben.

## Zugeklappter Mac

macOS kann nur den ganzen Mac wach halten, nicht eine einzelne App. Mit **Einstellungen → Weiterlaufen bei zugeklapptem Mac** schaltet TailBridge
den Ruhezustand beim Zuklappen **nur aus, solange die Brücke läuft**, macht das Display beim Zuklappen aus und erlaubt den Ruhezustand bei jedem
Stopp wieder – optional nur am Netzteil. Dafür richtet TailBridge einmalig eine Berechtigung ein (`/etc/sudoers.d/tailbridge`), die ausschließlich
`pmset -a disablesleep 0/1` ohne Passwort erlaubt. `./uninstall.sh` entfernt sie wieder.

## Eigene Icons

`AppIcon.icns`, `menubar-on.png` und `menubar-off.png` (36×36 px, Template-Bilder mit 144 dpi) in einen Ordner `custom-icons/` neben `install.sh` legen – oder nach `~/.config/tailbridge/icons/` – und `./install.sh` erneut ausführen. Der Ordner wird von git ignoriert.

## Einstellungen, Deinstallation, Lizenz

- Einstellungen: im Menü unter **Einstellungen** (gespeichert in `~/.config/tailbridge/config`, alle Optionen in [`config.example`](config.example))
- Probleme: `tailbridge doctor` ausführen – prüft alles und sagt, was zu tun ist
- Updates: Menü → **Einstellungen → Nach Updates suchen** oder `tailbridge update`
- Deinstallieren: `./uninstall.sh`
- Lizenz: [MIT](LICENSE)

<sub>TailBridge ist ein unabhängiges Projekt und steht in keiner Verbindung zu Tailscale Inc. oder dem Jellyfin-Projekt.</sub>
