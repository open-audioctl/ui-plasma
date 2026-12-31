pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "I18n.js" as I18n

ColumnLayout {
    id: soundControls

    required property Sound mixer
    required property bool quickOutputsVisible
    required property bool showHeadsetArtwork
    required property bool showMicrophone
    required property var artworkResolver
    property ShellTranslations translations: null

    signal allOutputsRequested()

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

    function tr1(enTemplate, ruTemplate, arg1) {
        return translations
            ? translations.tr1(enTemplate, ruTemplate, arg1)
            : I18n.tr1(null, enTemplate, ruTemplate, arg1);
    }

    function resolveArtwork(pulseObj) {
        if (!showHeadsetArtwork || !pulseObj || typeof artworkResolver !== "function") {
            return "";
        }
        return String(artworkResolver(pulseObj) || "");
    }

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

    ColumnLayout {
        id: quickOutputsCol
        objectName: "quick-output-list"
        Layout.fillWidth: true
        visible: soundControls.quickOutputsVisible
        spacing: 2

        Repeater {
            model: soundControls.quickOutputsVisible ? soundControls.mixer.outputs : null

            delegate: NativeListRow {
                id: outDelegate
                required property var model
                required property int index
                readonly property var dev: model.PulseObject
                readonly property bool isDefault: Boolean(dev?.default)
                readonly property string photo: soundControls.resolveArtwork(dev)

                objectName: "quick-output-" + index
                Layout.fillWidth: true
                visible: index < 4 || isDefault
                highlighted: isDefault
                onClicked: {
                    if (dev) {
                        dev.default = true;
                    }
                }

                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing

                    Image {
                        source: outDelegate.photo
                        visible: outDelegate.photo.length > 0 && status === Image.Ready
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Layout.preferredWidth
                        fillMode: Image.PreserveAspectFit
                        mipmap: true
                    }

                    Kirigami.Icon {
                        visible: outDelegate.photo.length === 0
                        source: /headset|headphone|bluez/i.test(outDelegate.dev?.name || "")
                            ? "audio-headphones"
                            : "audio-speakers"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Layout.preferredWidth
                    }

                    PC.Label {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: outDelegate.dev?.description ?? ""
                        font.weight: outDelegate.isDefault ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }

                    Kirigami.Icon {
                        visible: outDelegate.isDefault
                        source: "emblem-checked"
                        color: Kirigami.Theme.highlightColor
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Layout.preferredWidth
                    }
                }
            }
        }

        NativeListRow {
            Layout.fillWidth: true
            visible: soundControls.mixer.outputs.count > 4
            onClicked: soundControls.allOutputsRequested()

            contentItem: RowLayout {
                spacing: Kirigami.Units.smallSpacing

                PC.Label {
                    Layout.fillWidth: true
                    text: soundControls.tr1(
                        "All output devices (%1)…",
                        "Все устройства вывода (%1)…",
                        soundControls.mixer.outputs.count
                    )
                    font: Kirigami.Theme.smallFont
                    opacity: 0.78
                }

                Kirigami.Icon {
                    source: "go-next"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Layout.preferredWidth
                    opacity: 0.65
                }
            }
        }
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
