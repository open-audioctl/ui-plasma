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
- Open the color wheel on a device card, select **Edit color** in a section, or choose **Custom** in a color preset. Edit any active group with HSV, RGB sliders, or hex input. **Apply** sends only the changed channels across all drafts. **Cancel** discards every draft.
- A microphone can share a card with a linked audio interface. Use the subtitle to open its color section and the driver's quick toggle to switch the light on or off.

## Installation

Use Plasma 6 with `plasma-pa`. Open **Add Widgets → Get New Widgets** and search for [Sound and Audio Devices](https://store.kde.org/p/2386000/). The standalone widget includes a working mixer. Add it to the panel, connect a supported headset and open **Sound**. Choose **Install components** or **Install driver**, review the packages, then open the terminal to confirm. On Arch, the terminal checks out the exact AUR revisions bundled in the widget and verifies every selected recipe version before running `makepkg`; Git and `base-devel` provide the build tools. The panel checks the driver and device again after installation.

**Later** postpones a suggestion until the next observed connection. **Hide for this model** persists across sign-ins. Restore suggestions, switch them off, check the base package or update installed components in **Devices and network**. For an unknown device, [request support](https://github.com/open-audioctl/daemon/issues/new) with the model and the name of its companion app.

### Arch Linux (AUR)

Run `yay -S open-audioctl-plasma` or `paru -S open-audioctl-plasma`. The AUR widget depends on the base service. Vendor drivers remain optional. If both copies are installed, Plasma uses the user copy first. Update it through KDE Store or move that copy aside after backing up its settings to use the system package.

### Ubuntu / Debian

On Debian 13 KDE or Kubuntu 26.04, download the widget from [GitHub Releases](https://github.com/open-audioctl/ui-plasma/releases/latest). Native components require amd64.

```bash
curl -fLO https://github.com/open-audioctl/ui-plasma/releases/download/v1.3.1/open-audioctl-plasma_1.3.1-1_all.deb
sudo apt install ./open-audioctl-plasma_1.3.1-1_all.deb
```

The Store installation needs `curl` and `ca-certificates` for downloads. After confirmation the client checks each selected release file against the SHA-256 bundled in the widget and verifies its package name, architecture and version before starting APT. The widget release is the trust anchor. There is no separate signed APT repository. Install a newer widget to get updated package hashes.

## Configuration

Right-click the widget to open its settings.

| Page | Preferences |
| --- | --- |
| General | Popup width (340–540 px), microphone slider, device artwork, quick controls, middle click, Shift+wheel, volume feedback and tooltip details |
| Devices and network | Follow the active output, poll every 5–120 seconds while open, warn before reconnecting, show update banners, check on connection and set the update proxy |

The proxy field accepts HTTP, HTTPS, SOCKS5 and SOCKS5h. Leave it empty for environment settings or direct access. Masking hides credentials on screen. Plasma and the daemon store them as plain text.

## Documentation

- [Development, Packaging & Testing](docs/development.md) — manual Arch package builds, per-user installation from source, QML linting, and offscreen tests.

## License

This project is licensed under [MITNC-1.1](LICENSE).
