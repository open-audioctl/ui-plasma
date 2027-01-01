pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "I18n.js" as I18n
import "RgbColor.js" as RgbColor

QQC2.Popup {
    id: picker

    required property string sectionTitle
    required property var groups
    required property bool loading
    property ShellTranslations translations: null
    property string selectedPrefix: ""
    property var drafts: ({})
    property real hue
    property real saturation
    property real value

    readonly property var activeGroup: groups.find(group => group.rgb.prefix === selectedPrefix) || groups[0] || null
    readonly property bool initialized: activeGroup !== null
    readonly property var activeRgb: initialized ? draftRgb(activeGroup) : []
    readonly property string pickedHex: initialized ? RgbColor.toHex(activeRgb) : ""

    signal applyRequested(var writes)

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    function draftRgb(group) {
        return group.rgb.channels.map(c => drafts[c.id] ?? c.value);
    }

    // Track edits per channel so a new snapshot can refresh untouched values.
    function updateDraft(rgb) {
        const next = Object.assign({}, drafts);
        activeGroup.rgb.channels.forEach((c, i) => {
            if (rgb[i] === c.value) delete next[c.id];
            else next[c.id] = rgb[i];
        });
        drafts = next;
    }

    function loadHandles(rgb) {
        const color = Qt.rgba(rgb[0] / 255, rgb[1] / 255, rgb[2] / 255, 1);
        hue = Math.max(0, color.hsvHue);
        saturation = color.hsvSaturation;
        value = color.hsvValue;
    }

    function updateFromHandles() {
        const color = Qt.hsva(hue, saturation, value, 1);
        updateDraft([color.r, color.g, color.b].map(channel => Math.round(channel * 255)));
    }

    function setHue(nextHue) {
        hue = Math.max(0, Math.min(1, nextHue));
        updateFromHandles();
    }

    function setSv(nextSat, nextVal) {
        saturation = Math.max(0, Math.min(1, nextSat));
        value = Math.max(0, Math.min(1, nextVal));
        updateFromHandles();
    }

    function setChannel(index, channel) {
        const rgb = draftRgb(activeGroup);
        rgb[index] = Math.round(channel);
        updateDraft(rgb);
        loadHandles(rgb);
    }

    function acceptHex() {
        const rgb = RgbColor.fromHex(hexInput.text);
        if (initialized && rgb) {
            updateDraft(rgb);
            loadHandles(rgb);
        }
        hexInput.text = pickedHex.toUpperCase();
    }

    function submitColors() {
        const writes = [];
        for (const group of groups) {
            for (const channel of group.rgb.channels) {
                const value = drafts[channel.id];
                if (value !== undefined && value !== channel.value) {
                    writes.push({controlId: channel.id, value});
                }
            }
        }
        applyRequested(writes);
    }

    function openFor(group) {
        drafts = {};
        selectedPrefix = group?.rgb.prefix || "";
        if (activeGroup) loadHandles(draftRgb(activeGroup));
        open();
    }

    onActiveGroupChanged: {
        if (activeGroup) loadHandles(draftRgb(activeGroup));
    }
    onPickedHexChanged: hexInput.text = pickedHex.toUpperCase()

    parent: QQC2.Overlay.overlay
    modal: true
    dim: true
    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside
    x: parent ? Math.round((parent.width - width) / 2) : 0
    y: parent ? Math.round((parent.height - height) / 2) : 0
    padding: Kirigami.Units.largeSpacing

    background: Rectangle {
        color: Kirigami.Theme.backgroundColor
        border.color: Kirigami.Theme.disabledTextColor
        border.width: 1
        radius: Kirigami.Units.cornerRadius
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.mediumSpacing

        PC.Label {
            objectName: "color-picker-title"
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: picker.sectionTitle
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.weight: Font.DemiBold
        }

        PC.BusyIndicator {
            Layout.alignment: Qt.AlignHCenter
            visible: picker.loading
            running: visible
        }

        PC.Label {
            Layout.alignment: Qt.AlignHCenter
            visible: !picker.loading && !picker.initialized
            text: picker.tr("No controls available", "Нет доступных настроек")
        }

        GridLayout {
            Layout.fillWidth: true
            columns: Math.min(3, Math.max(1, picker.groups.length))
            uniformCellWidths: true
            columnSpacing: Kirigami.Units.smallSpacing
            visible: picker.initialized

            Repeater {
                model: picker.groups
                delegate: PC.ToolButton {
                    id: swatch
                    required property var modelData
                    readonly property string prefix: modelData.rgb.prefix
                    objectName: "color-group-" + prefix
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    flat: true
                    text: modelData.title || ""
                    Accessible.name: text
                    checked: picker.activeGroup?.rgb.prefix === prefix
                    onClicked: picker.selectedPrefix = prefix
                    contentItem: ColumnLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: Kirigami.Units.iconSizes.medium
                            implicitHeight: implicitWidth
                            radius: width / 2
                            color: RgbColor.toHex(picker.draftRgb(swatch.modelData))
                            border.width: swatch.checked ? 3 : 1
                            border.color: swatch.checked ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                        }
                        PC.Label {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: swatch.text
                            textFormat: Text.PlainText
                            visible: text.length > 0
                            font: Kirigami.Theme.smallFont
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }

        // Saturation / Value square
        Item {
            id: svArea
            objectName: "color-picker-sv-area"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 6
            visible: picker.initialized

            Rectangle {
                anchors.fill: parent
                radius: Kirigami.Units.cornerRadius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#ffffff" }
                    GradientStop { position: 1; color: Qt.hsva(picker.hue, 1, 1, 1) }
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: Kirigami.Units.cornerRadius
                gradient: Gradient {
                    GradientStop { position: 0; color: "#00000000" }
                    GradientStop { position: 1; color: "#ff000000" }
                }
            }
            Rectangle {
                width: Kirigami.Units.gridUnit * 0.85
                height: width
                radius: width / 2
                x: Math.max(0, Math.min(parent.width - width, picker.saturation * parent.width - width / 2))
                y: Math.max(0, Math.min(parent.height - height, (1 - picker.value) * parent.height - height / 2))
                color: "transparent"
                border.color: "#ffffff"
                border.width: 2
            }
            MouseArea {
                objectName: "color-picker-sv-mouse"
                anchors.fill: parent
                function updateAt(mx, my) {
                    picker.setSv(mx / width, 1 - my / height);
                }
                onPressed: mouse => updateAt(mouse.x, mouse.y)
                onPositionChanged: mouse => { if (pressed) updateAt(mouse.x, mouse.y); }
            }
        }

        // Hue rainbow bar
        Item {
            id: hueBar
            visible: picker.initialized
            objectName: "color-picker-hue-bar"
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 0.85

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#ff0000" }
                    GradientStop { position: 0.166; color: "#ffff00" }
                    GradientStop { position: 0.333; color: "#00ff00" }
                    GradientStop { position: 0.5; color: "#00ffff" }
                    GradientStop { position: 0.666; color: "#0000ff" }
                    GradientStop { position: 0.833; color: "#ff00ff" }
                    GradientStop { position: 1.0; color: "#ff0000" }
                }
            }
            Rectangle {
                width: Kirigami.Units.gridUnit * 0.6
                height: parent.height + 4
                y: -2
                radius: width / 2
                x: Math.max(0, Math.min(parent.width - width, picker.hue * parent.width - width / 2))
                color: "transparent"
                border.color: "#ffffff"
                border.width: 2
            }
            MouseArea {
                objectName: "color-picker-hue-mouse"
                anchors.fill: parent
                function updateAt(mx) {
                    picker.setHue(mx / width);
                }
                onPressed: mouse => updateAt(mouse.x)
                onPositionChanged: mouse => { if (pressed) updateAt(mouse.x); }
            }
        }

        Repeater {
            model: picker.initialized ? ["r", "g", "b"] : []
            delegate: RowLayout {
                id: channelRow
                required property string modelData
                required property int index
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                PC.Label {
                    text: channelRow.modelData.toUpperCase()
                    font.family: "monospace"
                }
                PC.Slider {
                    id: channelSlider
                    objectName: "color-channel-" + channelRow.modelData
                    Layout.fillWidth: true
                    Accessible.name: [picker.tr("Red", "Красный"), picker.tr("Green", "Зелёный"), picker.tr("Blue", "Синий")][channelRow.index]
                    from: 0
                    to: 255
                    stepSize: 1
                    snapMode: PC.Slider.SnapAlways
                    value: picker.activeRgb[channelRow.index] ?? from
                    onMoved: picker.setChannel(channelRow.index, value)
                }
                PC.Label {
                    Layout.minimumWidth: Kirigami.Units.gridUnit * 2
                    horizontalAlignment: Text.AlignRight
                    font.family: "monospace"
                    text: String(Math.round(channelSlider.value))
                }
            }
        }

        // All channels edit a local draft until Apply.
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.mediumSpacing

            Rectangle {
                objectName: "color-picker-preview"
                Layout.preferredWidth: Kirigami.Units.gridUnit * 1.6
                Layout.preferredHeight: Kirigami.Units.gridUnit * 1.6
                radius: Kirigami.Units.cornerRadius
                visible: picker.initialized
                color: picker.pickedHex || "transparent"
                border.color: Kirigami.Theme.disabledTextColor
                border.width: 1
            }

            QQC2.TextField {
                id: hexInput
                objectName: "color-picker-hex-input"
                Layout.preferredWidth: Kirigami.Units.gridUnit * 6
                visible: picker.initialized
                horizontalAlignment: TextInput.AlignHCenter
                font.family: "monospace"
                maximumLength: 7
                inputMethodHints: Qt.ImhNoPredictiveText
                selectByMouse: true
                validator: RegularExpressionValidator { regularExpression: /^#?[0-9A-Fa-f]{0,6}$/ }
                Accessible.name: picker.tr("Hex color", "Цвет в HEX")
                background: Rectangle {
                    color: "transparent"
                    border.width: 1
                    border.color: hexInput.activeFocus ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                    radius: Kirigami.Units.cornerRadius
                }
                onAccepted: picker.acceptHex()
                onEditingFinished: picker.acceptHex()
            }

            Item { Layout.fillWidth: true }

            PC.ToolButton {
                objectName: "color-picker-cancel"
                flat: true
                icon.name: "dialog-cancel"
                display: PC.AbstractButton.TextOnly
                text: picker.tr("Cancel", "Отмена")
                PC.ToolTip.text: text
                PC.ToolTip.visible: hovered
                onClicked: picker.close()
            }

            PC.ToolButton {
                objectName: "color-picker-apply"
                enabled: picker.initialized
                flat: true
                icon.name: "dialog-ok-apply"
                display: PC.AbstractButton.TextOnly
                text: picker.tr("Apply", "Применить")
                PC.ToolTip.text: text
                PC.ToolTip.visible: hovered
                onClicked: {
                    picker.submitColors();
                    picker.close();
                }
            }
        }
    }
}
