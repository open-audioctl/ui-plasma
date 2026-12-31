pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "I18n.js" as I18n
import "ListUtil.js" as ListUtil

ColumnLayout {
    id: eqSection
    objectName: "eqSection"

    required property var control
    property bool isWritable: false
    property bool busy: false
    property bool suppressEmit: false

    property var originalBands: []
    property var pendingBands: []
    property var originalExtraSliders: []
    property var pendingExtraSliders: []
    property string lastControlId: ""
    property string lastCurveRevision: ""
    property int activeBandIndex: -1
    property ShellTranslations translations: null

    signal valueSubmitted(string controlId, var value, var confirmPrompt, bool expectsReconnect)

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    readonly property bool isCurve: Boolean(control && String(control.kind || "") === "curve")
    readonly property int curveMin: (control && typeof control.min === "number") ? control.min : -6
    readonly property int curveMax: (control && typeof control.max === "number") ? control.max : 6
    readonly property int curveStep: (control && typeof control.step === "number" && control.step > 0) ? control.step : 1
    readonly property string curveUnit: (control && control.unit) ? String(control.unit) : ""
    readonly property bool controlWritable: Boolean(control && control.writable === true)
    readonly property string applyLabel: (control && control.applyLabel)
        ? String(control.applyLabel)
        : tr("Apply", "Применить")
    readonly property string cancelLabel: (control && control.cancelLabel)
        ? String(control.cancelLabel)
        : tr("Cancel", "Отмена")
    readonly property bool curveDirty: isCurve
        && (!arrayItemsEqual(originalBands, pendingBands) || !arrayItemsEqual(originalExtraSliders, pendingExtraSliders))

    function deepCloneArray(arr) {
        return ListUtil.toList(arr).map(function (item) {
            return Object.assign({}, item);
        });
    }

    function arrayItemsEqual(a, b) {
        if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length) {
            return false;
        }
        for (let i = 0; i < a.length; ++i) {
            if (String(a[i].id) !== String(b[i].id) || Number(a[i].value) !== Number(b[i].value)) {
                return false;
            }
        }
        return true;
    }

    function formatSigned(val, forceSign) {
        const n = Math.round(Number(val) || 0);
        if (n > 0 && forceSign) {
            return "+" + n;
        }
        return String(n);
    }

    function formatWithUnit(val, unit, forceSign) {
        const base = formatSigned(val, forceSign);
        const u = String(unit || "").trim();
        return u.length > 0 ? (base + " " + u) : base;
    }

    function formatHeaderMeta() {
        if (!isCurve || !Array.isArray(pendingBands) || pendingBands.length === 0) {
            return "";
        }
        if (activeBandIndex >= 0 && activeBandIndex < pendingBands.length) {
            const b = pendingBands[activeBandIndex];
            const valText = formatSigned(b.value, true) + (curveUnit.length > 0 ? (" " + curveUnit) : "");
            return String(b.fullLabel || b.shortLabel || "") + " · " + valText;
        }
        const rangeText = formatSigned(curveMin, true) + "…" + formatSigned(curveMax, true)
            + (curveUnit.length > 0 ? (" " + curveUnit) : "");
        return curveDirty ? (tr("Modified", "Изменено") + " · " + rangeText) : rangeText;
    }

    function updateBandValue(index, newValue) {
        if (!Array.isArray(pendingBands) || index < 0 || index >= pendingBands.length) {
            return;
        }
        const clamped = Math.max(curveMin, Math.min(curveMax, Math.round(newValue)));
        if (Number(pendingBands[index].value) === clamped) {
            return;
        }
        const copy = deepCloneArray(pendingBands);
        copy[index].value = clamped;
        pendingBands = copy;
    }

    function updateExtraSliderValue(index, newValue) {
        if (!Array.isArray(pendingExtraSliders) || index < 0 || index >= pendingExtraSliders.length) {
            return;
        }
        const item = pendingExtraSliders[index];
        const sMin = typeof item.min === "number" ? item.min : curveMin;
        const sMax = typeof item.max === "number" ? item.max : curveMax;
        const clamped = Math.max(sMin, Math.min(sMax, Math.round(newValue)));
        if (Number(item.value) === clamped) {
            return;
        }
        const copy = deepCloneArray(pendingExtraSliders);
        copy[index].value = clamped;
        pendingExtraSliders = copy;
    }

    function resetDraft() {
        pendingBands = deepCloneArray(originalBands);
        pendingExtraSliders = deepCloneArray(originalExtraSliders);
    }

    function submitDraft() {
        if (suppressEmit || !control || !isCurve || !isWritable) {
            return;
        }
        const payload = {
            revision: String(control.revision || ""),
            bands: pendingBands.map(function (b) {
                return { id: String(b.id), value: Math.round(Number(b.value) || 0) };
            }),
            extraSliders: pendingExtraSliders.map(function (s) {
                return { id: String(s.id), value: Math.round(Number(s.value) || 0) };
            })
        };
        valueSubmitted(
            String(control.id),
            payload,
            control.confirm || null,
            Boolean(control.expectsReconnect)
        );
    }

    onControlChanged: {
        const nextId = control && control.id ? String(control.id) : "";
        const isCurveNext = Boolean(control && control.kind === "curve");
        const nextRev = isCurveNext ? String(control.revision || "") : "";
        const preserveDraft = isCurveNext
            && nextId.length > 0
            && nextId === lastControlId
            && nextRev === lastCurveRevision
            && curveDirty;
        if (!preserveDraft) {
            activeBandIndex = -1;
        }
        if (isCurveNext) {
            originalBands = deepCloneArray(control.bands);
            originalExtraSliders = deepCloneArray(control.extraSliders);
            if (!preserveDraft) {
                pendingBands = deepCloneArray(control.bands);
                pendingExtraSliders = deepCloneArray(control.extraSliders);
            }
            lastCurveRevision = nextRev;
        } else {
            originalBands = [];
            pendingBands = [];
            originalExtraSliders = [];
            pendingExtraSliders = [];
            lastCurveRevision = "";
        }
        lastControlId = nextId;
    }

    spacing: Kirigami.Units.smallSpacing

    RowLayout {
        id: eqBandsRow
        objectName: "eqBandsRow"
        Layout.fillWidth: true
        spacing: 0

        Repeater {
            id: eqBandsRepeater
            model: Array.isArray(eqSection.pendingBands) ? eqSection.pendingBands.length : 0

            ColumnLayout {
                id: bandColumn
                required property int index
                readonly property var bandData: (Array.isArray(eqSection.pendingBands) && index < eqSection.pendingBands.length)
                    ? eqSection.pendingBands[index]
                    : ({ id: "", shortLabel: "", fullLabel: "", value: 0 })
                readonly property int bandValue: Number(bandData.value) || 0
                readonly property bool isActive: bandSlider.pressed || bandSlider.hovered || bandSlider.visualFocus

                objectName: "eqBandColumn_" + index
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2

                PlasmaComponents3.Label {
                    objectName: "eqBandGain_" + bandColumn.index
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: eqSection.formatSigned(bandColumn.bandValue, true)
                    font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize)
                    font.weight: (bandColumn.bandValue !== 0 || bandColumn.isActive) ? Font.DemiBold : Font.Normal
                    color: bandColumn.isActive
                        ? Kirigami.Theme.highlightColor
                        : (bandColumn.bandValue !== 0 ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor)
                }

                T.Slider {
                    id: bandSlider
                    objectName: "eqBandSlider_" + bandColumn.index
                    orientation: Qt.Vertical
                    Layout.fillWidth: true
                    Layout.preferredHeight: 112
                    Layout.minimumWidth: 0
                    from: eqSection.curveMin
                    to: eqSection.curveMax
                    stepSize: eqSection.curveStep
                    snapMode: T.Slider.SnapAlways
                    enabled: eqSection.isWritable
                    hoverEnabled: true
                    topPadding: 7
                    bottomPadding: 7
                    leftPadding: 0
                    rightPadding: 0
                    Accessible.role: Accessible.Slider
                    Accessible.name: String(bandColumn.bandData.fullLabel || bandColumn.bandData.shortLabel || "")
                        + ", " + eqSection.formatWithUnit(bandColumn.bandValue, eqSection.curveUnit, true)

                    Binding on value {
                        value: bandColumn.bandValue
                        when: !bandSlider.pressed
                        restoreMode: Binding.RestoreNone
                    }

                    onMoved: {
                        eqSection.updateBandValue(bandColumn.index, Math.round(value));
                    }

                    onPressedChanged: {
                        if (pressed) {
                            eqSection.activeBandIndex = bandColumn.index;
                        } else if (eqSection.activeBandIndex === bandColumn.index && !hovered) {
                            eqSection.activeBandIndex = -1;
                        }
                    }

                    onHoveredChanged: {
                        if (hovered) {
                            eqSection.activeBandIndex = bandColumn.index;
                        } else if (eqSection.activeBandIndex === bandColumn.index && !pressed && !visualFocus) {
                            eqSection.activeBandIndex = -1;
                        }
                    }

                    onVisualFocusChanged: {
                        if (visualFocus) {
                            eqSection.activeBandIndex = bandColumn.index;
                        } else if (eqSection.activeBandIndex === bandColumn.index && !pressed && !hovered) {
                            eqSection.activeBandIndex = -1;
                        }
                    }

                    background: Item {
                        id: bandTrackBg
                        readonly property real handleHalf: bandSlider.handle ? (bandSlider.handle.height / 2) : 6
                        readonly property real trackTop: bandSlider.topPadding + handleHalf
                        readonly property real trackSpan: Math.max(1, bandSlider.availableHeight - handleHalf * 2)
                        readonly property real zeroRatio: (bandSlider.to > bandSlider.from)
                            ? Math.max(0, Math.min(1, (bandSlider.to - 0) / (bandSlider.to - bandSlider.from)))
                            : 0.5
                        readonly property real zeroY: trackTop + zeroRatio * trackSpan
                        readonly property real handleCenterY: trackTop + bandSlider.visualPosition * trackSpan

                        Rectangle {
                            x: 0
                            y: Math.round(bandTrackBg.zeroY)
                            width: bandTrackBg.width
                            height: 1
                            color: Kirigami.Theme.textColor
                            opacity: 0.14
                        }

                        Rectangle {
                            x: Math.round((bandTrackBg.width - width) / 2)
                            y: Math.round(bandTrackBg.trackTop)
                            width: 4
                            height: Math.max(2, Math.round(bandTrackBg.trackSpan))
                            radius: 2
                            color: Kirigami.Theme.textColor
                            opacity: bandSlider.enabled ? 0.18 : 0.12
                        }

                        Rectangle {
                            x: Math.round((bandTrackBg.width - width) / 2)
                            y: Math.round(Math.min(bandTrackBg.zeroY, bandTrackBg.handleCenterY))
                            width: 4
                            height: Math.round(Math.abs(bandTrackBg.handleCenterY - bandTrackBg.zeroY))
                            radius: 2
                            color: Kirigami.Theme.highlightColor
                            opacity: bandSlider.enabled ? 0.9 : 0.45
                        }
                    }

                    handle: Item {
                        id: bandHandle
                        x: Math.round((bandSlider.width - width) / 2)
                        y: Math.round(bandSlider.topPadding + bandSlider.visualPosition * (bandSlider.availableHeight - height))
                        implicitWidth: 12
                        implicitHeight: 12

                        Rectangle {
                            anchors.centerIn: parent
                            width: bandHandle.width + 6
                            height: bandHandle.height + 6
                            radius: width / 2
                            color: bandSlider.visualFocus ? Kirigami.Theme.focusColor : Kirigami.Theme.hoverColor
                            opacity: bandSlider.visualFocus ? 0.35 : (bandSlider.enabled && bandSlider.hovered ? 0.22 : 0)
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: (bandSlider.enabled && (bandSlider.pressed || bandSlider.hovered))
                                ? Kirigami.Theme.highlightColor
                                : Kirigami.Theme.backgroundColor
                            border.width: 2
                            border.color: bandSlider.enabled
                                ? Kirigami.Theme.highlightColor
                                : Kirigami.Theme.disabledTextColor
                        }
                    }
                }

                PlasmaComponents3.Label {
                    objectName: "eqBandFreq_" + bandColumn.index
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: String(bandColumn.bandData.shortLabel || "")
                    font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize)
                    color: bandColumn.isActive ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                }
            }
        }
    }

    Repeater {
        id: extraSlidersRepeater
        model: Array.isArray(eqSection.pendingExtraSliders) ? eqSection.pendingExtraSliders.length : 0

        RowLayout {
            id: extraRow
            required property int index
            readonly property var sliderData: (Array.isArray(eqSection.pendingExtraSliders) && index < eqSection.pendingExtraSliders.length)
                ? eqSection.pendingExtraSliders[index]
                : ({ id: "", label: "", value: 0, min: -10, max: 10, step: 1, unit: "" })
            readonly property int sliderMin: typeof sliderData.min === "number" ? sliderData.min : eqSection.curveMin
            readonly property int sliderMax: typeof sliderData.max === "number" ? sliderData.max : eqSection.curveMax
            readonly property int sliderStep: (typeof sliderData.step === "number" && sliderData.step > 0) ? sliderData.step : 1
            readonly property int sliderValue: Number(sliderData.value) || 0
            readonly property string sliderUnit: sliderData.unit !== undefined && sliderData.unit !== null
                ? String(sliderData.unit)
                : eqSection.curveUnit

            objectName: "eqExtraRow_" + String(sliderData.id || index)
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                text: String(extraRow.sliderData.label || "")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                wrapMode: Text.WordWrap
            }

            PlasmaComponents3.Slider {
                id: extraSlider
                objectName: "eqExtraSlider_" + String(extraRow.sliderData.id || extraRow.index)
                Layout.fillWidth: true
                enabled: eqSection.isWritable
                from: extraRow.sliderMin
                to: extraRow.sliderMax
                stepSize: extraRow.sliderStep
                snapMode: PlasmaComponents3.Slider.SnapAlways
                Accessible.name: String(extraRow.sliderData.label || "")

                Binding on value {
                    value: extraRow.sliderValue
                    when: !extraSlider.pressed
                    restoreMode: Binding.RestoreNone
                }

                onMoved: {
                    eqSection.updateExtraSliderValue(extraRow.index, Math.round(value));
                }
            }

            PlasmaComponents3.Label {
                objectName: "eqExtraValue_" + String(extraRow.sliderData.id || extraRow.index)
                text: eqSection.formatWithUnit(extraRow.sliderValue, extraRow.sliderUnit, extraRow.sliderMin < 0)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                horizontalAlignment: Text.AlignRight
            }
        }
    }

    RowLayout {
        id: eqActionsRow
        Layout.fillWidth: true
        visible: eqSection.controlWritable
        spacing: Kirigami.Units.smallSpacing

        Item {
            Layout.fillWidth: true
        }

        PlasmaComponents3.Button {
            id: cancelCurveButton
            objectName: "eqCancelButton"
            text: eqSection.cancelLabel
            enabled: !eqSection.busy && eqSection.curveDirty
            onClicked: eqSection.resetDraft()
        }

        PlasmaComponents3.Button {
            id: applyCurveButton
            objectName: "eqApplyButton"
            text: eqSection.applyLabel
            highlighted: eqSection.curveDirty
            enabled: !eqSection.busy && eqSection.curveDirty
            onClicked: eqSection.submitDraft()
        }
    }
}
