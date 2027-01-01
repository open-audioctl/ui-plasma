pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "I18n.js" as I18n

QQC2.Popup {
    id: picker

    property string deviceId: ""
    property string sectionId: ""
    property var sectionSnapshot: null
    property string activeSlot: "unmuted"
    property var slotColors: ({ "unmuted": "#22c55e", "muted": "#e82a2a", "mic": "#38bdf8" })
    property var initialColors: ({})
    property string initialMode: ""
    property string requestedSlot: ""
    property bool initialized: false
    property bool microphoneMuted: false
    property real hue: 0.33
    property real saturation: 0.6
    property real value: 0.8
    property bool syncingSlot: false

    property ShellTranslations translations: null

    signal applyRequested(string deviceId, var colors, string mode)

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    readonly property color pickedColor: Qt.hsva(hue, saturation, value, 1)
    readonly property string pickedHex: colorToHex(pickedColor)

    function colorToHex(c) {
        const r = Math.max(0, Math.min(255, Math.round(c.r * 255)));
        const g = Math.max(0, Math.min(255, Math.round(c.g * 255)));
        const b = Math.max(0, Math.min(255, Math.round(c.b * 255)));
        return "#" + ("0" + r.toString(16)).slice(-2)
            + ("0" + g.toString(16)).slice(-2)
            + ("0" + b.toString(16)).slice(-2);
    }

    function hexToRgbParts(hex) {
        const s = String(hex || "#000000").replace("#", "");
        return [
            parseInt(s.slice(0, 2), 16) || 0,
            parseInt(s.slice(2, 4), 16) || 0,
            parseInt(s.slice(4, 6), 16) || 0
        ];
    }

    function colorToHsv(c) {
        const r = c.r, g = c.g, b = c.b;
        const mx = Math.max(r, g, b), mn = Math.min(r, g, b);
        const d = mx - mn;
        let h = 0;
        if (d > 0.00001) {
            if (mx === r) h = ((g - b) / d) % 6;
            else if (mx === g) h = (b - r) / d + 2;
            else h = (r - g) / d + 4;
            h = (h / 6 + 1) % 1;
        }
        return { h: h, s: mx > 0 ? d / mx : 0, v: mx };
    }

    function refreshHexInput() {
        if (hexInput) {
            hexInput.text = pickedHex.toUpperCase();
        }
    }

    function applyHexText(raw) {
        const match = /^#?([0-9A-Fa-f]{6})$/.exec(String(raw || "").trim());
        if (!match) {
            return false;
        }
        const next = Object.assign({}, slotColors);
        next[activeSlot] = "#" + match[1].toLowerCase();
        slotColors = next;
        loadSlotIntoHandles(activeSlot);
        return true;
    }

    function loadSlotIntoHandles(slot) {
        syncingSlot = true;
        const hsv = colorToHsv(Qt.color(String(slotColors[slot] || "#22c55e")));
        hue = hsv.h;
        saturation = hsv.s;
        value = hsv.v;
        syncingSlot = false;
        refreshHexInput();
    }

    function commitHandlesToSlot() {
        if (syncingSlot) {
            return;
        }
        const next = Object.assign({}, slotColors);
        next[activeSlot] = colorToHex(Qt.hsva(hue, saturation, value, 1));
        slotColors = next;
    }

    function setHue(nextHue) {
        syncingSlot = true;
        hue = Math.max(0, Math.min(1, nextHue));
        syncingSlot = false;
        commitHandlesToSlot();
    }

    function setSv(nextSat, nextVal) {
        syncingSlot = true;
        saturation = Math.max(0, Math.min(1, nextSat));
        value = Math.max(0, Math.min(1, nextVal));
        syncingSlot = false;
        commitHandlesToSlot();
    }

    function setChannel(index, channel) {
        const parts = hexToRgbParts(slotColors[activeSlot]);
        parts[index] = Math.round(channel);
        const next = Object.assign({}, slotColors);
        next[activeSlot] = colorToHex(Qt.rgba(parts[0] / 255, parts[1] / 255, parts[2] / 255, 1));
        slotColors = next;
        loadSlotIntoHandles(activeSlot);
    }

    function submitColors() {
        const changed = {};
        for (const slot of ["mic", "unmuted", "muted"]) {
            if (initialColors[slot] !== slotColors[slot]) {
                changed[slot] = hexToRgbParts(slotColors[slot]);
            }
        }
        const manual = initialMode === "manual" && activeSlot === "unmuted";
        const mode = activeSlot === "mic" ? "mic_color" : manual ? "manual" : "mute_sync";
        applyRequested(deviceId, changed, mode);
    }

    function findControlValue(cid, fallback) {
        const snap = sectionSnapshot;
        if (!snap || !snap.groups) {
            return fallback;
        }
        for (const grp of snap.groups) {
            for (const c of (grp.controls || [])) {
                if (c && String(c.id) === cid) {
                    return c.value;
                }
            }
        }
        return fallback;
    }

    function readSlotsFromSection() {
        if (initialized || sectionSnapshot?.deviceId !== deviceId || sectionSnapshot?.sectionId !== sectionId) {
            return;
        }
        const mode = findControlValue("link_mode", "mute_sync");
        initialMode = mode;
        activeSlot = requestedSlot || (mode === "mic_color" ? "mic" : mode === "mute_sync" && microphoneMuted ? "muted" : "unmuted");
        slotColors = {
            "unmuted": colorToHex(Qt.rgba(
                Number(findControlValue("unmuted_r", 34)) / 255,
                Number(findControlValue("unmuted_g", 197)) / 255,
                Number(findControlValue("unmuted_b", 94)) / 255, 1)),
            "muted": colorToHex(Qt.rgba(
                Number(findControlValue("muted_r", 232)) / 255,
                Number(findControlValue("muted_g", 42)) / 255,
                Number(findControlValue("muted_b", 42)) / 255, 1)),
            "mic": colorToHex(Qt.rgba(
                Number(findControlValue("mic_r", 56)) / 255,
                Number(findControlValue("mic_g", 189)) / 255,
                Number(findControlValue("mic_b", 248)) / 255, 1))
        };
        initialColors = slotColors;
        loadSlotIntoHandles(activeSlot);
        refreshHexInput();
        initialized = true;
    }

    function openFor(targetDeviceId, targetSectionId, slot) {
        requestedSlot = slot || "";
        deviceId = String(targetDeviceId || "");
        sectionId = String(targetSectionId || "");
        initialized = false;
        readSlotsFromSection();
        open();
    }

    onSectionSnapshotChanged: {
        if (visible) {
            readSlotsFromSection();
        }
    }
    onPickedHexChanged: refreshHexInput()
    onActiveSlotChanged: refreshHexInput()
    Component.onCompleted: refreshHexInput()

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

    component SlotButton: PC.ToolButton {
        id: swatch
        required property string slot
        required property string symbol
        required property string caption
        Layout.fillWidth: true
        objectName: "color-slot-" + slot
        flat: true
        enabled: picker.initialized
        display: PC.AbstractButton.IconOnly
        PC.ToolTip.text: text
        PC.ToolTip.visible: hovered
        onClicked: {
            picker.activeSlot = slot;
            picker.loadSlotIntoHandles(slot);
        }
        contentItem: ColumnLayout {
            spacing: Kirigami.Units.smallSpacing
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: implicitWidth
                radius: width / 2
                color: picker.slotColors[swatch.slot]
                border.width: picker.activeSlot === swatch.slot ? 3 : 1
                border.color: picker.activeSlot === swatch.slot ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    source: swatch.symbol
                    isMask: true
                    color: parent.color.hslLightness > 0.55 || parent.color.g > 0.65 ? "black" : "white"
                }
            }
            PC.Label {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter
                text: swatch.caption
                font: Kirigami.Theme.smallFont
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
        }
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.mediumSpacing

        PC.Label {
            Layout.alignment: Qt.AlignHCenter
            text: picker.tr("Boom arm lighting", "Подсветка штанги")
            font.weight: Font.DemiBold
        }

        RowLayout {
            Layout.fillWidth: true
            uniformCellSizes: true
            spacing: Kirigami.Units.smallSpacing

            SlotButton {
                slot: "mic"
                caption: picker.tr("Fixed", "Постоянный")
                symbol: "color-picker"
                text: picker.tr("Fixed boom arm color", "Постоянный цвет пантографа")
            }
            SlotButton {
                slot: "unmuted"
                caption: picker.tr("Mic on", "Микр. вкл.")
                symbol: "microphone-sensitivity-high"
                text: picker.tr("Color when microphone is on", "Цвет при включённом звуке микрофона")
            }
            SlotButton {
                slot: "muted"
                caption: picker.tr("Muted", "Микр. выкл.")
                symbol: "microphone-sensitivity-muted"
                text: picker.tr("Color when microphone is muted", "Цвет при выключенном звуке микрофона")
            }
        }

        PC.Label {
            Layout.alignment: Qt.AlignHCenter
            font: Kirigami.Theme.smallFont
            text: picker.activeSlot === "mic" ? picker.tr("Independent of mute", "Не зависит от микрофона")
                : picker.activeSlot === "unmuted" && picker.initialMode === "manual"
                    ? picker.tr("Manual color", "Цвет вручную")
                : picker.activeSlot === "muted" ? picker.tr("When muted", "Когда микрофон выключен")
                : picker.tr("When unmuted", "Когда микрофон включён")
        }

        PC.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 16
            visible: picker.activeSlot !== "mic" && !(picker.activeSlot === "unmuted" && picker.initialMode === "manual")
                && (picker.activeSlot === "muted") !== picker.microphoneMuted
            text: picker.activeSlot === "muted"
                ? picker.tr("This color appears when you mute the mic.", "Штанга загорится этим цветом, когда вы выключите микрофон.")
                : picker.tr("This color appears when you unmute the mic.", "Штанга загорится этим цветом, когда вы включите микрофон.")
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            font: Kirigami.Theme.smallFont
        }

        // Saturation / Value square
        Item {
            id: svArea
            objectName: "color-picker-sv-area"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 6
            enabled: picker.initialized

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
            enabled: picker.initialized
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
            model: ["r", "g", "b"]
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
                    enabled: picker.initialized
                    Accessible.name: [picker.tr("Red", "Красный"), picker.tr("Green", "Зелёный"), picker.tr("Blue", "Синий")][channelRow.index]
                    from: 0
                    to: 255
                    stepSize: 1
                    snapMode: PC.Slider.SnapAlways
                    value: picker.hexToRgbParts(picker.slotColors[picker.activeSlot])[channelRow.index]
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
                color: picker.pickedColor
                border.color: Kirigami.Theme.disabledTextColor
                border.width: 1
            }

            QQC2.TextField {
                id: hexInput
                objectName: "color-picker-hex-input"
                Layout.preferredWidth: Kirigami.Units.gridUnit * 6
                enabled: picker.initialized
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
                onAccepted: {
                    picker.applyHexText(text);
                    picker.refreshHexInput();
                }
                onEditingFinished: {
                    picker.applyHexText(text);
                    picker.refreshHexInput();
                }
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
                enabled: picker.initialized && picker.sectionSnapshot?.deviceId === picker.deviceId
                    && picker.sectionSnapshot?.sectionId === picker.sectionId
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
