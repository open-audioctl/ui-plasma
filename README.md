<p align="center">
  <img src="docs/assets/logo.svg" alt="open-audioctl/ui-plasma" width="640">
</p>

[![CI](https://github.com/open-audioctl/ui-plasma/actions/workflows/ci.yml/badge.svg)](https://github.com/open-audioctl/ui-plasma/actions/workflows/ci.yml)
[![License: MITNC-1.1](https://img.shields.io/badge/License-MITNC--1.1-blue.svg)](LICENSE)
[![Contract](https://img.shields.io/badge/Contract-v1.0-0ea5e9.svg)](https://github.com/open-audioctl/contract)
[![Plasma 6](https://img.shields.io/badge/KDE%20Plasma-6-1d99f3.svg)](https://kde.org/plasma-desktop/)

**Sound and Audio Devices** is a KDE Plasma 6 tray widget for system volume, application audio, and settings for devices supported by `open-audioctl`.

## Screenshots

| Device overview and system mixer | 10-band custom equalizer | Settings and firmware update progress |
| --- | --- | --- |
| [![Device overview and system mixer](docs/screenshots/overview.png)](docs/screenshots/overview.png) | [![10-band custom equalizer curve editor](docs/screenshots/equalizer.png)](docs/screenshots/equalizer.png) | [![Settings and firmware update progress](docs/screenshots/firmware.png)](docs/screenshots/firmware.png) |

## Features

- Switch audio devices, adjust output and microphone volume, and mix individual playback and recording streams. The mixer works without the daemon.
- See battery levels, charging status, device artwork, and notices for supported devices.
- Adjust features such as noise control and equalizer presets. Check for firmware updates and follow installation progress on supported devices.

## Installation

Use KDE Plasma 6 with its `plasma-pa` audio integration. Install the optional `open-audioctl` daemon and a compatible driver for hardware-specific controls. After installing the widget, add **Sound and Audio Devices** in Plasma's **Add Widgets** panel.

### Arch Linux (AUR)

```bash
yay -S open-audioctl-plasma open-audioctl
```

### Ubuntu / Debian (`.deb`, KDE Plasma 6)

For KDE Plasma 6 desktops (Kubuntu 24.10+, KDE Neon, Debian 13+), download the `.deb` from [GitHub Releases](https://github.com/open-audioctl/ui-plasma/releases/latest):

```bash
curl -fLO https://github.com/open-audioctl/ui-plasma/releases/download/v1.1.2/open-audioctl-plasma_1.1.2-1_all.deb
sudo apt install ./open-audioctl-plasma_1.1.2-1_all.deb
```

### Manual Arch package build

The [PKGBUILD](packaging/PKGBUILD) defines `open-audioctl-plasma`. Build and install it with `makepkg -si` from a prepared release tarball directory.

### Per-user installation from source

Run this from the repository root in your Plasma session.

```bash
kpackagetool6 --type Plasma/Applet --install plasmoid
```

Use `--upgrade` in place of `--install` to update an existing per-user installation.

## Configuration

Right-click the widget to open its settings.

| Area | Preferences |
| --- | --- |
| Popup | Width (340–540 px), output device list, microphone controls, device artwork, and additional quick controls |
| Tray | Middle-click action (mute output, cycle the device's primary mode, or mute microphone), Shift+wheel for microphone volume, volume feedback, and device details in the tooltip |
| Devices | Follow the active output, battery polling interval (5–120 seconds), and an extra warning before changes that may reconnect the device |
| Updates | Show the firmware update banner, check for updates on connection, and optionally use an HTTP, HTTPS, or SOCKS5 proxy for checks and downloads |

## Development and testing

The [Arch Linux CI workflow](.github/workflows/ci.yml) installs the Plasma and Qt dependencies. Run the same checks from the repository root.

```bash
python3 -m json.tool plasmoid/metadata.json >/dev/null
bash scripts/lint-qml.sh
kpackagetool6 --type Plasma/Applet --appstream-metainfo plasmoid
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input plasmoid/tests
```

## License

This project is licensed under [MITNC-1.1](LICENSE).
