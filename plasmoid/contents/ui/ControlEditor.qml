pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "I18n.js" as I18n

Item {
    id: editor

    required property var control
    property bool busy: false
    property bool compactSegmented: false
    property bool suppressEmit: true
    property alias selectedLocalFile: actionControl.selectedLocalFile
    property alias activeBandIndex: eqSection.activeBandIndex
    property alias pendingBands: eqSection.pendingBands
    property alias pendingExtraSliders: eqSection.pendingExtraSliders
    readonly property bool curveDirty: eqSection.curveDirty
    property ShellTranslations translations: null

    signal valueSubmitted(string controlId, var value, var confirmPrompt, bool expectsReconnect)
    signal actionTriggered(string actionId, var args, var confirmPrompt, bool expectsReconnect)
    signal cancelActionTriggered(string cancelActionId)

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    readonly property string controlKind: (control && control.kind) ? String(control.kind) : ""
    readonly property bool isToggle: controlKind === "toggle"
    readonly property bool isChoice: controlKind === "choice"
    readonly property bool isRange: controlKind === "range"
    readonly property bool isCurve: controlKind === "curve"
    readonly property bool isAction: controlKind === "action"
    readonly property bool isProgress: controlKind === "progress"
    readonly property bool isText: controlKind === "text"
    readonly property bool isKnownKind: isToggle || isChoice || isRange || isCurve || isAction || isProgress || isText
    readonly property bool isUnknownKind: Boolean(control) && !isKnownKind

    readonly property bool isSegmentedChoice: choiceControl.isSegmentedChoice
    readonly property bool isDropdownChoice: choiceControl.isDropdownChoice
    readonly property bool isWritable: Boolean(control && isKnownKind && !isProgress && !isText && control.writable === true && !busy)

    readonly property string resolvedLabel: (control && control.label) ? String(control.label) : ""
    readonly property string controlHint: (control && control.hint) ? String(control.hint) : ""
    readonly property string descriptionText: {
        if (controlHint.length > 0) {
            return controlHint;
        }
        if (isChoice && choiceControl.selectedChoiceHint.length > 0) {
            return choiceControl.selectedChoiceHint;
        }
        return "";
    }
    readonly property bool hasDescription: descriptionText.length > 0
    readonly property string reasonText: (control && control.disabledReason) ? String(control.disabledReason) : ""
    readonly property bool hasReason: reasonText.length > 0

    readonly property string textUrl: (isText && control && control.url && /^https:\/\/\S+$/.test(String(control.url)))
        ? String(control.url)
        : ""

    implicitWidth: Kirigami.Units.gridUnit * 16
    implicitHeight: content.implicitHeight

    function formatSignedNumber(val, forceSign) {
        const n = Math.round(Number(val) || 0);
        if (n > 0 && forceSign) {
            return "+" + n;
        }
        return String(n);
    }

    function formatRangeReadout(val) {
        if (!control || control.value === null || control.value === undefined) {
            return "—";
        }
        const rounded = Math.round(Number(val));
        if (!rangeSlider.pressed && !rangeSlider.keyAdjusting
                && control.formattedValue
                && rounded === Math.round(Number(control.value))) {
            return String(control.formattedValue);
        }
        const signed = (typeof control.min === "number" && control.min < 0);
        const base = formatSignedNumber(rounded, signed);
        const unit = (control.unit !== undefined && control.unit !== null) ? String(control.unit).trim() : "";
        return unit.length > 0 ? (base + " " + unit) : base;
    }

    function emitRangeValue(val) {
        if (!suppressEmit && isRange && isWritable) {
            const rounded = Math.round(val);
            if (typeof control.value === "number" && Math.round(control.value) === rounded) {
                return;
            }
            valueSubmitted(String(control.id), rounded, control.confirm || null, Boolean(control.expectsReconnect));
        }
    }

    onControlChanged: {
        suppressEmit = true;
        rangeSlider.pendingEmit = false;
        rangeSlider.keyAdjusting = false;
        suppressEmit = false;
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Kirigami.Units.smallSpacing

        // Header row (hidden for progress card and compact primary segmented selector)
        GridLayout {
            id: headerGrid
            Layout.fillWidth: true
            visible: !editor.isProgress && !(editor.isSegmentedChoice && editor.compactSegmented)
            columns: (editor.isDropdownChoice && choiceControl.choiceStacked) ? 1 : 2
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Math.round(Kirigami.Units.smallSpacing / 2)

            PlasmaComponents3.Label {
                id: titleLabel
                objectName: "controlTitleLabel"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                text: editor.resolvedLabel
                wrapMode: Text.WordWrap
                color: (editor.control && editor.control.writable === false && !editor.isText && !editor.isCurve)
                    ? Kirigami.Theme.disabledTextColor
                    : Kirigami.Theme.textColor
            }

            RowLayout {
                id: rightSlot
                Layout.fillWidth: editor.isDropdownChoice && choiceControl.choiceStacked
                Layout.alignment: (editor.isDropdownChoice && choiceControl.choiceStacked)
                    ? Qt.AlignLeft
                    : (Qt.AlignRight | Qt.AlignVCenter)
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Label {
                    id: textValueLabel
                    objectName: "textValueLabel"
                    visible: editor.isText
                    Layout.alignment: Qt.AlignVCenter
                    Layout.maximumWidth: editor.width > 0 ? Math.round(editor.width * 0.55) : Kirigami.Units.gridUnit * 12
                    text: (editor.control && editor.control.value !== null && editor.control.value !== undefined)
                        ? String(editor.control.value)
                        : "—"
                    font.family: (editor.control && editor.control.monospace === true)
                        ? "monospace"
                        : Kirigami.Theme.defaultFont.family
                    horizontalAlignment: Text.AlignRight
                    wrapMode: Text.WordWrap
                    opacity: 0.85
                }

                PlasmaComponents3.Label {
                    id: unknownControlLabel
                    objectName: "unknownControlLabel"
                    visible: editor.isUnknownKind
                    Layout.alignment: Qt.AlignVCenter
                    Layout.maximumWidth: editor.width > 0 ? Math.round(editor.width * 0.55) : Kirigami.Units.gridUnit * 12
                    text: (editor.control && editor.control.value !== undefined && editor.control.value !== null)
                        ? String(editor.control.value)
                        : editor.tr("Unsupported (read-only)", "Не поддерживается (только чтение)")
                    horizontalAlignment: Text.AlignRight
                    wrapMode: Text.WordWrap
                    color: Kirigami.Theme.disabledTextColor
                }

                PlasmaComponents3.Label {
                    id: rangeValueLabel
                    objectName: "rangeValueLabel"
                    visible: editor.isRange
                    Layout.alignment: Qt.AlignVCenter
                    text: editor.formatRangeReadout(rangeSlider.value)
                    horizontalAlignment: Text.AlignRight
                    font.weight: rangeSlider.pressed ? Font.DemiBold : Font.Normal
                    color: rangeSlider.pressed ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                    opacity: rangeSlider.pressed ? 1.0 : 0.85
                }

                PlasmaComponents3.Label {
                    id: curveMetaLabel
                    objectName: "curveMetaLabel"
                    visible: editor.isCurve && eqSection.pendingBands.length > 0
                    Layout.alignment: Qt.AlignVCenter
                    text: eqSection.formatHeaderMeta()
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    color: (eqSection.activeBandIndex >= 0 || eqSection.curveDirty)
                        ? Kirigami.Theme.highlightColor
                        : Kirigami.Theme.disabledTextColor
                }

                PlasmaComponents3.Switch {
                    id: toggleControl
                    objectName: "toggleControl"
                    visible: editor.isToggle
                    enabled: editor.isWritable
                    Layout.alignment: Qt.AlignVCenter
                    Accessible.name: editor.resolvedLabel
                    checked: editor.control ? Boolean(editor.control.value) : false

                    onToggled: {
                        const nextValue = checked;
                        checked = Qt.binding(function () {
                            return editor.control ? Boolean(editor.control.value) : false;
                        });
                        if (!editor.suppressEmit && editor.isWritable) {
                            editor.valueSubmitted(
                                String(editor.control.id),
                                nextValue,
                                editor.control.confirm || null,
                                Boolean(editor.control.expectsReconnect)
                            );
                        }
                    }
                }

                ChoiceControl {
                    id: choiceControl
                    visible: editor.isDropdownChoice
                    Layout.fillWidth: choiceStacked
                    Layout.maximumWidth: editor.width > 0 ? editor.width : Kirigami.Units.gridUnit * 20
                    Layout.alignment: Qt.AlignVCenter
                    control: editor.control
                    isWritable: editor.isWritable
                    busy: editor.busy
                    suppressEmit: editor.suppressEmit
                    containerWidth: editor.width
                    resolvedLabel: editor.resolvedLabel
                    titleFont: titleLabel.font
                    onValueSubmitted: function (controlId, value, confirmPrompt, expectsReconnect) {
                        editor.valueSubmitted(controlId, value, confirmPrompt, expectsReconnect);
                    }
                }

                PlasmaComponents3.Button {
                    id: inlineActionButton
                    objectName: "actionButton"
                    visible: editor.isAction && !actionControl.actionHasMultiOptions && !actionControl.acceptsLocalFile
                    enabled: editor.isWritable
                    text: (editor.control && editor.control.buttonLabel) ? String(editor.control.buttonLabel) : ""
                    icon.name: (editor.control && editor.control.icon) ? String(editor.control.icon) : ""
                    highlighted: Boolean(editor.control && editor.control.emphasis === "primary")
                    icon.color: (editor.control && editor.control.emphasis === "destructive")
                        ? Kirigami.Theme.negativeTextColor
                        : Kirigami.Theme.textColor
                    onClicked: actionControl.triggerAction()
                }
            }
        }

        // Clickable HTTPS link for kind === "text"
        PlasmaComponents3.ToolButton {
            id: textUrlButton
            objectName: "textUrlButton"
            visible: editor.textUrl.length > 0
            flat: true
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            leftPadding: 0
            rightPadding: 0
            icon.name: "internet-web-browser"
            text: editor.textUrl
            onClicked: Qt.openUrlExternally(editor.textUrl)

            contentItem: RowLayout {
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    source: "internet-web-browser"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Layout.preferredWidth
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: editor.textUrl
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.linkColor
                    elide: Text.ElideRight
                }
            }
        }

        // Segmented choice buttons (equal-width native Plasma buttons with optional option.icon)
        SegmentedChoiceControl {
            id: segmentedRow
            Layout.fillWidth: true
            visible: editor.isSegmentedChoice && choiceControl.hasChoiceOptions
            control: editor.control
            options: choiceControl.choiceOptions
            isWritable: editor.isWritable
            suppressEmit: editor.suppressEmit
            onValueSubmitted: function (controlId, value, confirmPrompt, expectsReconnect) {
                editor.valueSubmitted(controlId, value, confirmPrompt, expectsReconnect);
            }
        }

        // Control or selected-choice description (shown once, never duplicated;
        // segmented mode buttons surface hints in hover tooltips instead)
        PlasmaComponents3.Label {
            id: descriptionLabel
            objectName: "descriptionLabel"
            Layout.fillWidth: true
            visible: editor.hasDescription && !editor.isProgress && !editor.isSegmentedChoice
            text: editor.descriptionText
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.textColor
            opacity: 0.72
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }

        // Extended action UI (single-option hint, multi-option combo, local file chooser)
        ActionControl {
            id: actionControl
            Layout.fillWidth: true
            control: editor.control
            isWritable: editor.isWritable
            suppressEmit: editor.suppressEmit
            resolvedLabel: editor.resolvedLabel
            descriptionText: editor.descriptionText
            translations: editor.translations
            onActionTriggered: function (actionId, args, confirmPrompt, expectsReconnect) {
                editor.actionTriggered(actionId, args, confirmPrompt, expectsReconnect);
            }
        }

        // Range slider (emits once on release or keyboard key release)
        SoundSlider {
            id: rangeSlider
            objectName: "rangeSlider"
            Layout.fillWidth: true
            visible: editor.isRange
            enabled: editor.isWritable
            from: (editor.control && typeof editor.control.min === "number") ? editor.control.min : 0
            to: (editor.control && typeof editor.control.max === "number") ? editor.control.max : 100
            stepSize: (editor.control && typeof editor.control.step === "number" && editor.control.step > 0)
                ? editor.control.step
                : 1
            snapMode: PlasmaComponents3.Slider.SnapAlways
            Accessible.name: editor.resolvedLabel

            property bool pendingEmit: false
            property bool keyAdjusting: false

            Binding on value {
                value: (editor.control && typeof editor.control.value === "number")
                    ? editor.control.value
                    : rangeSlider.from
                when: !rangeSlider.pressed && !rangeSlider.pendingEmit && !rangeSlider.keyAdjusting
                restoreMode: Binding.RestoreNone
            }

            onMoved: {
                if (pressed || keyAdjusting) {
                    pendingEmit = true;
                }
            }

            onPressedChanged: {
                if (!pressed && pendingEmit) {
                    const target = Math.round(value);
                    pendingEmit = false;
                    editor.emitRangeValue(target);
                }
            }

            Keys.onPressed: function (event) {
                if (event.key === Qt.Key_Left || event.key === Qt.Key_Right
                        || event.key === Qt.Key_Up || event.key === Qt.Key_Down
                        || event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown
                        || event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                    keyAdjusting = true;
                    event.accepted = false;
                }
            }

            Keys.onReleased: function (event) {
                if (!event.isAutoRepeat
                        && (event.key === Qt.Key_Left || event.key === Qt.Key_Right
                            || event.key === Qt.Key_Up || event.key === Qt.Key_Down
                            || event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown
                            || event.key === Qt.Key_Home || event.key === Qt.Key_End)) {
                    const shouldEmit = pendingEmit;
                    const target = Math.round(value);
                    keyAdjusting = false;
                    pendingEmit = false;
                    if (shouldEmit) {
                        editor.emitRangeValue(target);
                    }
                }
            }
        }

        // Curve editor (arbitrary bands + extraSliders, submitting revision-checked CurveEdit)
        EqCurveEditor {
            id: eqSection
            Layout.fillWidth: true
            visible: editor.isCurve && pendingBands.length > 0
            control: editor.control
            isWritable: editor.isWritable
            busy: editor.busy
            suppressEmit: editor.suppressEmit
            translations: editor.translations
            onValueSubmitted: function (controlId, value, confirmPrompt, expectsReconnect) {
                editor.valueSubmitted(controlId, value, confirmPrompt, expectsReconnect);
            }
        }

        // Progress card (read-only live operation status with optional cancel action)
        ProgressCard {
            id: progressCard
            Layout.fillWidth: true
            visible: editor.isProgress
            control: editor.control
            resolvedLabel: editor.resolvedLabel
            onCancelActionTriggered: function (cancelActionId) {
                editor.cancelActionTriggered(cancelActionId);
            }
        }

        // Disabled reason (read-only explanation)
        PlasmaComponents3.Label {
            id: reasonLabel
            objectName: "reasonLabel"
            Layout.fillWidth: true
            visible: editor.hasReason
            text: editor.reasonText
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.disabledTextColor
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }
    }
}
