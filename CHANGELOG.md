# Changelog

All notable changes to this project will be documented in this file. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.1.2] - 2026-12-31

### Fixed
- Synchronized compact picker column width and fixed percentage label width across stacked `Audio Output` and `Microphone` rows so both volume sliders align pixel-for-pixel.

## [1.1.1] - 2026-12-31

### Fixed
- Release version metadata (`metadata.json`, `PKGBUILD`, `CHANGELOG.md`).

## [1.1.0] - 2026-12-31

### Added
- 15-language UI shell translations (`Translations.js`) and automatic system locale fallback chain (`I18n.js`).

## [1.0.0] - 2026-12-31

### Added

- Standalone KDE Plasma 6 tray mixer with output switching, microphone controls, and per-application playback and recording levels.
- Vendor-agnostic `open-audioctl` v1.0 client that displays device metrics, settings, and firmware progress over session D-Bus.
- Modular editors for toggles, choices, ranges, equalizer curves, and actions, plus read-only text and progress displays.
- Arch Linux package recipe for system-wide installation of the plasmoid.
