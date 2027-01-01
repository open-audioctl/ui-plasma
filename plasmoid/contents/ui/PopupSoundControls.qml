pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: soundControls

    required property Sound mixer
    required property bool showHeadsetArtwork
    required property bool showMicrophone
    required property var artworkResolver
    property ShellTranslations translations: null

    readonly property real syncedPickerNaturalWidth: showMicrophone
        ? Math.max(outputRow.compactPickerImplicitWidth, inputRow.compactPickerImplicitWidth)
        : outputRow.compactPickerImplicitWidth
    readonly property real syncedPickerWidth: width > 0
        ? Math.min(
            syncedPickerNaturalWidth,
            Math.max(Kirigami.Units.gridUnit * 6, Math.floor(width * 0.42))
        )
        : syncedPickerNaturalWidth

    spacing: Kirigami.Units.smallSpacing

    VolumeRow {
        id: outputRow
        Layout.fillWidth: true
        objectName: "output"
        sound: soundControls.mixer
        target: soundControls.mixer.output
        compact: true
        compactPickerWidth: soundControls.syncedPickerWidth
        showArtwork: soundControls.showHeadsetArtwork
        artworkResolver: soundControls.artworkResolver
        translations: soundControls.translations
    }

    VolumeRow {
        id: inputRow
        Layout.fillWidth: true
        objectName: "input"
        visible: soundControls.showMicrophone
        sound: soundControls.mixer
        target: soundControls.mixer.input
        microphone: true
        compact: true
        compactPickerWidth: soundControls.syncedPickerWidth
        showArtwork: false
        translations: soundControls.translations
    }
}
