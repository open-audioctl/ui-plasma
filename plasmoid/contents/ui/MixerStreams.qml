pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.private.volume as Pulse
import "I18n.js" as I18n

ColumnLayout {
    id: streams
    required property Sound sound
    property bool showDevices: false
    readonly property bool hasStreams: playback.count > 0 || recording.count > 0
    property bool showArtwork: true
    property var artworkResolver: null
    property ShellTranslations translations: null
    spacing: Kirigami.Units.mediumSpacing

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    component StreamList: ColumnLayout {
        id: list
        property bool microphone: false
        readonly property int count: items.count
        visible: count > 0
        spacing: Kirigami.Units.smallSpacing

        PlasmaExtras.ListSectionHeader {
            Layout.fillWidth: true
            label: list.microphone ? streams.tr("Recording", "Запись") : streams.tr("Playback", "Воспроизведение")
        }

        Repeater {
            id: items
            model: Pulse.PulseObjectFilterModel {
                sourceModel: list.microphone ? streams.sound.recording : streams.sound.playback
                filters: [
                    {
                        role: "VirtualStream",
                        value: false
                    }
                ]
            }
            delegate: VolumeRow {
                required property var model
                Layout.fillWidth: true
                sound: streams.sound
                target: model.PulseObject
                microphone: list.microphone
                stream: true
                showArtwork: streams.showArtwork
                artworkResolver: streams.artworkResolver
                translations: streams.translations
                objectName: microphone ? "recording-stream" : "playback-stream"
            }
        }
    }

    StreamList {
        id: playback
        Layout.fillWidth: true
    }

    StreamList {
        id: recording
        Layout.fillWidth: true
        microphone: true
    }

    PlasmaExtras.PlaceholderMessage {
        objectName: "empty-streams"
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.largeSpacing
        visible: !streams.hasStreams
        iconName: "audio-volume-muted"
        text: streams.tr("No active applications", "Нет активных приложений")
        explanation: streams.tr("Applications will appear here while playing or recording audio.", "Приложения появятся здесь, когда начнут воспроизводить или записывать звук.")
    }

    component DeviceList: ColumnLayout {
        id: list
        property bool microphone: false
        visible: streams.showDevices && items.count > 0
        spacing: Kirigami.Units.smallSpacing

        PlasmaExtras.ListSectionHeader {
            Layout.fillWidth: true
            label: list.microphone ? streams.tr("Inputs", "Входы") : streams.tr("Outputs", "Выходы")
        }

        Repeater {
            id: items
            model: streams.showDevices ? (list.microphone ? streams.sound.inputs : streams.sound.outputs) : null
            delegate: VolumeRow {
                required property var model
                Layout.fillWidth: true
                sound: streams.sound
                target: model.PulseObject
                microphone: list.microphone
                deviceRow: true
                showArtwork: streams.showArtwork
                artworkResolver: streams.artworkResolver
                translations: streams.translations
            }
        }
    }

    DeviceList {
        Layout.fillWidth: true
    }

    DeviceList {
        Layout.fillWidth: true
        microphone: true
    }
}
