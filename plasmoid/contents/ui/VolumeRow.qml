pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "I18n.js" as I18n

RowLayout {
    id: row
    required property Sound sound
    required property var target
    property bool microphone: false
    property bool stream: false
    property bool deviceRow: false
    property bool compact: false
    property bool inlineDevicePicker: false
    property bool showArtwork: true
    property var artworkResolver: null
    property ShellTranslations translations: null
    property real compactPickerWidth: 0
    readonly property int compactChevronSize: Math.round(Kirigami.Units.iconSizes.small * 0.75)
    readonly property real compactPickerImplicitWidth: Math.ceil(
        Math.max(compactLabelMetrics.advanceWidth, compactLabelMetrics.boundingRect.width) + 1
        + (devices.count > 1 ? (2 + compactChevronSize) : 0)
        + compactPicker.leftPadding
        + compactPicker.rightPadding
    )
    readonly property real compactPercentWidth: Math.ceil(
        Math.max(Kirigami.Units.gridUnit * 2.4, compactPercentMetrics.advanceWidth, compactPercentMetrics.boundingRect.width) + 1
    )
    readonly property real normalPercentWidth: Math.ceil(
        Math.max(Kirigami.Units.gridUnit * 2.5, normalPercentMetrics.advanceWidth, normalPercentMetrics.boundingRect.width) + 1
    )

    TextMetrics {
        id: compactLabelMetrics
        font: Kirigami.Theme.smallFont
        text: row.title
    }

    TextMetrics {
        id: compactPercentMetrics
        font: Kirigami.Theme.smallFont
        text: "150%"
    }

    TextMetrics {
        id: normalPercentMetrics
        font.weight: Font.DemiBold
        text: "150%"
    }

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    function openRoutesMenu(anchor) {
        routes.width = Math.min(row.width, Math.max(anchor.width, routes.implicitWidth));
        routes.popup(anchor, 0, anchor.height);
    }

    function resolveArtwork(pulseObj) {
        if (!showArtwork || !pulseObj || typeof artworkResolver !== "function") {
            return "";
        }
        return String(artworkResolver(pulseObj) || "");
    }

    readonly property bool showPhoto: deviceRow && !microphone && showArtwork
    readonly property string photo: showPhoto ? resolveArtwork(target) : ""
    readonly property var devices: microphone ? sound.inputs : sound.outputs
    readonly property string title: stream
        ? (target?.properties?.["application.name"] || target?.client?.name || target?.name || tr("Application", "Приложение"))
        : deviceRow
            ? (target?.description ?? "")
            : (microphone ? tr("Microphone", "Микрофон") : tr("Audio Output", "Вывод звука"))
    readonly property string endpoint: {
        if (!target) {
            return tr("No device", "Нет устройства");
        }
        if (!stream) {
            return target.description ?? "";
        }
        const count = devices.count;
        for (let i = 0; i < count; ++i) {
            const device = devices.data(devices.index(i, 0), devices.role("PulseObject"));
            if (device && device.index === target.deviceIndex) {
                return device.description;
            }
        }
        return tr("Device", "Устройство");
    }
    readonly property bool muted: target?.muted ?? false
    readonly property bool overdrive: !muted && level.value > 100

    spacing: compact ? Kirigami.Units.smallSpacing : Kirigami.Units.mediumSpacing

    PC.ToolButton {
        id: mute
        objectName: "mute"
        enabled: !!row.target
        flat: true
        Layout.alignment: Qt.AlignVCenter
        text: (row.muted ? row.tr("Unmute", "Включить") : row.tr("Mute", "Отключить")) + " · " + row.title
        display: PC.AbstractButton.IconOnly
        icon.name: row.sound.iconFor(row.target, row.microphone)
        icon.width: row.compact ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.smallMedium
        icon.height: row.compact ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.smallMedium
        icon.color: row.muted ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
        onClicked: row.target.muted = !row.muted
        PC.ToolTip.text: text
        PC.ToolTip.visible: hovered
    }

    // Compact single-row layout (used on Sound tab for Audio Output and Microphone rows).
    PC.ToolButton {
        id: compactPicker
        objectName: "compact-device-picker"
        visible: row.compact
        flat: true
        enabled: row.devices.count > 1
        Layout.alignment: Qt.AlignVCenter
        Layout.preferredWidth: row.compactPickerWidth > 0 ? row.compactPickerWidth : row.compactPickerImplicitWidth
        Layout.minimumWidth: Layout.preferredWidth
        Layout.maximumWidth: Layout.preferredWidth
        text: row.title
        PC.ToolTip.text: row.title + " · " + row.endpoint
        PC.ToolTip.visible: hovered && !routes.visible
        PC.ToolTip.delay: Kirigami.Units.toolTipDelay
        onClicked: row.openRoutesMenu(compactPicker)
        contentItem: RowLayout {
            spacing: 2
            PC.Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                horizontalAlignment: Text.AlignLeft
                elide: Text.ElideRight
                text: row.title
                font: Kirigami.Theme.smallFont
                opacity: 0.85
            }
            Kirigami.Icon {
                source: "go-down"
                visible: row.devices.count > 1
                Layout.preferredWidth: row.compactChevronSize
                Layout.preferredHeight: row.compactChevronSize
                opacity: 0.7
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        spacing: row.compact ? 0 : 2

        RowLayout {
            visible: !row.compact
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PC.ToolButton {
                id: picker
                objectName: "device-picker"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                flat: true
                enabled: !row.inlineDevicePicker && row.devices.count > 0 && (!row.stream || !!row.target)
                text: row.deviceRow
                    ? row.title + (row.target?.default
                        ? (" · " + row.tr("Default", "По умолчанию"))
                        : (" · " + row.tr("Set as default", "Выбрать по умолчанию")))
                    : row.title + " · " + row.endpoint
                onClicked: {
                    if (row.deviceRow) {
                        row.target.default = true;
                    } else if (!row.inlineDevicePicker) {
                        row.openRoutesMenu(picker);
                    }
                }
                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Image {
                        source: row.photo
                        visible: row.photo.length > 0 && status === Image.Ready
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Layout.preferredWidth
                        fillMode: Image.PreserveAspectFit
                        mipmap: true
                    }
                    Kirigami.Icon {
                        visible: row.stream
                        source: row.target?.iconName || "application-x-executable"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Layout.preferredWidth
                    }
                    PC.Label {
                        Layout.fillWidth: row.deviceRow || row.inlineDevicePicker
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: (row.deviceRow || row.inlineDevicePicker) ? picker.availableWidth : picker.availableWidth * 0.52
                        text: row.title
                        elide: Text.ElideRight
                        font.weight: Font.DemiBold
                    }
                    PC.Label {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        visible: !row.deviceRow && !row.inlineDevicePicker
                        text: row.endpoint
                        opacity: 0.72
                        elide: Text.ElideRight
                        font: Kirigami.Theme.smallFont
                    }
                    Kirigami.Icon {
                        source: row.deviceRow ? "emblem-checked" : "go-down"
                        visible: (!row.deviceRow && !row.inlineDevicePicker) || (row.deviceRow && !!row.target?.default)
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Layout.preferredWidth
                        opacity: row.deviceRow ? 1 : 0.75
                    }
                }
                PC.ToolTip.text: text
                PC.ToolTip.visible: hovered && !routes.visible
                PC.ToolTip.delay: Kirigami.Units.toolTipDelay
            }

            PC.Label {
                Layout.minimumWidth: row.normalPercentWidth
                Layout.preferredWidth: row.normalPercentWidth
                horizontalAlignment: Text.AlignRight
                color: (row.muted || row.overdrive) ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                font.weight: Font.DemiBold
                text: row.target ? Math.round(level.value) + "%" : "—"
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            SoundSlider {
                id: level
                objectName: "level"
                property bool feedbackPending: false
                Layout.fillWidth: true
                Accessible.name: row.title
                enabled: row.target?.volumeWritable ?? false
                opacity: row.muted ? 0.55 : 1
                from: 0
                to: Math.max(row.sound.maximum, row.sound.percent(row.target))
                stepSize: 1
                value: row.sound.percent(row.target)
                onMoved: {
                    row.sound.setPercent(row.target, value);
                    if (pressed) {
                        feedbackPending = true;
                    } else {
                        row.sound.playFeedback(row.target, row.microphone);
                    }
                }
                onPressedChanged: {
                    if (!pressed && feedbackPending) {
                        feedbackPending = false;
                        row.sound.playFeedback(row.target, row.microphone);
                    }
                }
            }

            PC.Label {
                visible: row.compact
                Layout.minimumWidth: row.compactPercentWidth
                Layout.preferredWidth: row.compactPercentWidth
                Layout.maximumWidth: row.compactPercentWidth
                horizontalAlignment: Text.AlignRight
                font: Kirigami.Theme.smallFont
                color: (row.muted || row.overdrive) ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                opacity: row.muted ? 1.0 : 0.82
                text: row.target ? Math.round(level.value) + "%" : "—"
            }
        }
    }

    PC.Menu {
        id: routes
        objectName: "routes"
        Instantiator {
            model: row.deviceRow ? null : row.devices
            delegate: PC.MenuItem {
                id: routeItem
                required property var model
                readonly property var device: model.PulseObject
                readonly property string photo: (!row.microphone && row.showArtwork) ? row.resolveArtwork(routeItem.device) : ""
                text: routeItem.device?.description ?? ""
                checked: Boolean(routeItem.device) && (row.stream ? row.target?.deviceIndex === routeItem.device.index : routeItem.device.default)
                icon.source: routeItem.photo
                icon.color: "transparent"
                icon.name: checked && !routeItem.photo ? "checkmark" : ""
                onTriggered: {
                    if (!routeItem.device) {
                        return;
                    }
                    if (row.stream) {
                        row.target.deviceIndex = routeItem.device.index;
                    } else {
                        routeItem.device.default = true;
                    }
                }
            }
            onObjectAdded: function (index, item) {
                routes.insertItem(index, item);
            }
            onObjectRemoved: function (_index, item) {
                routes.removeItem(item);
            }
        }
    }
}
