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
    property bool initialized: false
    property real hue: 0.33
    property real saturation: 0.6
    property real value: 0.8
    property bool syncingSlot: false

    property ShellTranslations translations: null

    signal applyRequested(string deviceId, string slotPrefix, int r, int g, int b)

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

    function loadSlotIntoHandles(slot) {
        syncingSlot = true;
        const hsv = colorToHsv(Qt.color(String(slotColors[slot] || "#22c55e")));
        hue = hsv.h;
        saturation = hsv.s;
        value = hsv.v;
        syncingSlot = false;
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
        loadSlotIntoHandles(activeSlot);
    }

    function openFor(targetDeviceId, targetSectionId) {
        deviceId = String(targetDeviceId || "");
        sectionId = String(targetSectionId || "");
        initialized = false;
        readSlotsFromSection();
        const mode = String(findControlValue("link_mode", "mute_sync"));
        activeSlot = mode === "mic_color" ? "mic" : "unmuted";
        loadSlotIntoHandles(activeSlot);
        initialized = sectionSnapshot !== null
            && String(sectionSnapshot.deviceId || "") === deviceId
            && String(sectionSnapshot.sectionId || "") === sectionId;
        open();
    }

    onSectionSnapshotChanged: {
        if (opened && !initialized && sectionSnapshot
                && String(sectionSnapshot.deviceId || "") === deviceId
                && String(sectionSnapshot.sectionId || "") === sectionId) {
            initialized = true;
            readSlotsFromSection();
        }
    }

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

        // Target color swatches: unmuted and muted colors — icons/colors only, hints on hover.
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.mediumSpacing

            PC.ToolButton {
                id: slotMicBtn
                objectName: "color-slot-mic"
                flat: true
                display: PC.AbstractButton.IconOnly
                text: picker.tr("Microphone color (Mic lighting mode)", "Цвет микрофона (режим «Подсветка микрофона»)")
                PC.ToolTip.text: text
                PC.ToolTip.visible: hovered
                onClicked: {
                    picker.activeSlot = "mic";
                    picker.loadSlotIntoHandles("mic");
                }
                contentItem: Rectangle {
                    implicitWidth: Kirigami.Units.iconSizes.large
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: picker.slotColors["mic"]
                    border.width: picker.activeSlot === "mic" ? 3 : 1
                    border.color: picker.activeSlot === "mic"
                        ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                }
            }

            PC.ToolButton {
                id: slotUnmutedBtn
                objectName: "color-slot-unmuted"
                flat: true
                display: PC.AbstractButton.IconOnly
                text: picker.tr("Color when microphone is on", "Цвет при включённом звуке микрофона")
                PC.ToolTip.text: text
                PC.ToolTip.visible: hovered
                onClicked: {
                    picker.activeSlot = "unmuted";
                    picker.loadSlotIntoHandles("unmuted");
                }
                contentItem: Rectangle {
                    implicitWidth: Kirigami.Units.iconSizes.large
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: picker.slotColors["unmuted"]
                    border.width: picker.activeSlot === "unmuted" ? 3 : 1
                    border.color: picker.activeSlot === "unmuted"
                        ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                }
            }

            PC.ToolButton {
                id: slotMutedBtn
                objectName: "color-slot-muted"
                flat: true
                display: PC.AbstractButton.IconOnly
                text: picker.tr("Color when microphone is muted", "Цвет при выключенном звуке микрофона")
                PC.ToolTip.text: text
                PC.ToolTip.visible: hovered
                onClicked: {
                    picker.activeSlot = "muted";
                    picker.loadSlotIntoHandles("muted");
                }
                contentItem: Rectangle {
                    implicitWidth: Kirigami.Units.iconSizes.large
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: picker.slotColors["muted"]
                    border.width: picker.activeSlot === "muted" ? 3 : 1
                    border.color: picker.activeSlot === "muted"
                        ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                }
            }
        }

        // Saturation / Value square
        Item {
            id: svArea
            objectName: "color-picker-sv-area"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
            Layout.preferredHeight: Kirigami.Units.gridUnit * 10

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

        // Preview + hex value + icon-only Cancel / Apply buttons with hover hints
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

            PC.Label {
                objectName: "color-picker-hex"
                text: picker.pickedHex.toUpperCase()
                font.family: "monospace"
            }

            Item { Layout.fillWidth: true }

            PC.ToolButton {
                objectName: "color-picker-cancel"
                flat: true
                icon.name: "dialog-cancel"
                display: PC.AbstractButton.IconOnly
                text: picker.tr("Cancel", "Отмена")
                PC.ToolTip.text: text
                PC.ToolTip.visible: hovered
                onClicked: picker.close()
            }

            PC.ToolButton {
                objectName: "color-picker-apply"
                flat: true
                icon.name: "dialog-ok-apply"
                display: PC.AbstractButton.IconOnly
                text: picker.tr("Apply color", "Применить цвет")
                PC.ToolTip.text: text
                PC.ToolTip.visible: hovered
                onClicked: {
                    const parts = picker.hexToRgbParts(picker.slotColors[picker.activeSlot]);
                    picker.applyRequested(picker.deviceId, picker.activeSlot, parts[0], parts[1], parts[2]);
                    picker.close();
                }
            }
        }
    }
}
