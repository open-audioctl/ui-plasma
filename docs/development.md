# Development, Packaging & Testing

## Manual Arch Package Build

The [PKGBUILD](../packaging/PKGBUILD) defines `open-audioctl-plasma`. Build and install it with `makepkg -si` from a prepared release tarball directory.

## Per-User Installation from Source

Run this from the repository root in your Plasma session:

```bash
kpackagetool6 --type Plasma/Applet --install plasmoid
```

Use `--upgrade` in place of `--install` to update an existing per-user installation.

## Development and Testing

The [Arch Linux CI workflow](../.github/workflows/ci.yml) installs the Plasma and Qt dependencies. Run the same checks from the repository root:

```bash
python3 -m json.tool plasmoid/metadata.json >/dev/null
bash scripts/lint-qml.sh
kpackagetool6 --type Plasma/Applet --appstream-metainfo plasmoid
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input plasmoid/tests
```

`lint-qml.sh` also checks that every literal text passed to `tr()`/`tr1()` in QML exists in all 14 locale catalogs in `Translations.js`, that the catalogs have matching key sets, and that the new color UI strings stay translated.
