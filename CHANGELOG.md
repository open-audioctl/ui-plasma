# Changelog

All notable changes to this project will be documented in this file. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.3.1] - 2027-01-02

### Fixed
- Pin Arch dependency installations to the reviewed AUR commit and version embedded in the widget. Download and verify every selected recipe before running any `PKGBUILD`, then build only those immutable local checkouts.
- Replace the obsolete AUR helper preference with explicit Git and makepkg detection. Keep separate AUR and Debian package-release versions, including FIFINE `1.0.0-13` for Arch and `1.0.0-1` for Debian.

## [1.3.0] - 2027-01-02

### Changed
- The color picker shows the active RGB groups and localized titles supplied by the driver. Apply sends only the channels you changed. Cancel discards all color drafts.
- Microphones and matching audio interfaces share a card when their driver links them through a color section. Light power uses the standard quick controls.
- Suggest the verified FIFINE driver for AM8 microphone gain and BM66PRO lighting without exposing AM8 ring controls.

## [1.2.9] - 2027-01-01

### Added
- Edit boom arm colors as a draft for fixed, mic-on, and muted slots together. The color picker now has RGB channel sliders, direct hex entry, and clear Cancel/Apply actions.
- Add an Edit color button inside each active boom arm lighting color card; selecting Custom in the preset list opens the same picker.

### Fixed
- Preserve the driver-localized lighting mode labels, hints, and group order in the boom arm section instead of overriding them in the widget.
- Reapply the selected color mode after editing colors from another slot, and keep light and static effect enabled when a preset is chosen.
- Remove redundant widget-side lighting writes; the driver owns turning the light on and switching Flow to Static when a color preset or channel is written.
- Restore missing translations for all new color UI strings across the 14 widget catalogs and check translation parity during QML lint.

## [1.2.8] - 2027-01-01

### Fixed
- Color selection activates the chosen fixed or mute-linked lighting mode. Applying a color turns on the light and switches a rainbow effect to a solid color. Pending changes finish when the popup closes.
- Device titles and subtitles share the native button padding.

## [1.2.7] - 2027-01-01

### Fixed
- Device subtitles have space inside the hover frame and stay aligned with the device name.
- The boom arm color picker selects the saved color mode when settings arrive after opening.

## [1.2.6] - 2027-01-01

### Changed
- Microphones use the same full-width header as headphones. A linked boom arm appears under the microphone name with a shortcut to lighting settings. Gain, color, light power and device settings share one row.

## [1.2.5] - 2027-01-01

### Changed
- A linked boom arm (with a `boom-link` section) is rendered together with its microphone in one horizontal pair row, never as a separate stacked card below. A microphone without a boom arm renders alone at full width with real hardware gain metric instead of a redundant "USB connected" badge.

## [1.2.4] - 2027-01-01

### Changed
- Compact microphone and boom arm blocks are strictly single-line icon cards: artwork, name and icon-only buttons on the card edge (RGB wheel on both; light on/off toggle on the boom arm card; settings gear). Full mode/status text moved to hover tooltips instead of an elided subtitle line.

## [1.2.3] - 2027-01-01

### Fixed
- Never silently drop `SetControl` writes while another write RPC is in flight: distinct controls (including R, G, B triplets from the color picker) queue and flush in order after the in-flight reply completes.
- Keep primary audio output card (`outputDeviceCard`, headsets with ANC/battery controls) full-width with its configured inline controls; only microphone and boom arm / extra compact cards share the two-column compact pair row.
- Show card-edge color wheel icon only for devices declaring the `boom-link` lighting section (never on unrelated headsets with color sections), and give it a section-title tooltip.

## [1.2.2] - 2027-01-01

### Added
- Two-column grid of hardware device cards on the Sound page (microphone first, then boom arm / extra hardware) so microphone and boom arm sit side-by-side on one row at standard popup width.
- Compact card-edge rainbow color-wheel icon next to device settings with a rich hover tooltip; clicking opens an inline color picker popup (unmuted / muted swatches, HSV square and hue bar, icon-only apply/cancel) writing existing R/G/B range controls without navigating away.
- Hover tooltip on the clickable device subtitle shortcut that jumps straight to its linked settings section.

### Fixed
- Primary audio output fallback now requires real `outputNames` routing nodes instead of any non-microphone device kind, so lighting accessories (`audio_interface` without outputs) never become primary output or input blocks.

## [1.2.1] - 2027-01-01

### Fixed
- Clear device errors when a headset disconnects and ignore replies from its previous connection.
- Choose an output from the volume row menu. The microphone slider stays directly below it when several outputs are available.

## [1.2.0] - 2027-01-01

### Changed
- Enable device-specific features from the Sound tab. Review and install only the required packages. Suggestions can be postponed, hidden by model or disabled. The standalone mixer also works on Plasma 6.3.

## [1.1.4] - 2027-01-01

### Changed
- Grouped settings into General and Devices and network. Existing preferences carry over.
- Added inline proxy validation, a clear button and a visibility toggle for addresses with credentials. Invalid edits leave the saved proxy unchanged.

## [1.1.3] - 2026-12-31

### Changed
- Replaced flat plain-text tray tooltip with a structured `TrayTooltip` layout featuring aligned output/microphone rows, shared `BatteryGauge` pills with charging/cached indicators, deduplicated device heading, separate status subtitle and update notice rows, and a muted controls hint footer.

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
