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
curl -fLO https://github.com/open-audioctl/ui-plasma/releases/download/v1.1.4/open-audioctl-plasma_1.1.4-1_all.deb
sudo apt install ./open-audioctl-plasma_1.1.4-1_all.deb
```

## Configuration

Right-click the widget to open its settings.

| Page | Preferences |
| --- | --- |
| General | Popup width (340–540 px), output list, microphone slider, device artwork, quick controls, middle click, Shift+wheel, volume feedback and tooltip details |
| Devices and network | Follow the active output, poll every 5–120 seconds while open, warn before reconnecting, show update banners, check on connection and set the update proxy |

The proxy field accepts HTTP, HTTPS, SOCKS5 and SOCKS5h. Leave it empty for environment settings or direct access. Masking hides credentials on screen. Plasma and the daemon store them as plain text.

## Documentation

- [Development, Packaging & Testing](docs/development.md) — manual Arch package builds, per-user installation from source, QML linting, and offscreen tests.

## License

This project is licensed under [MITNC-1.1](LICENSE).
