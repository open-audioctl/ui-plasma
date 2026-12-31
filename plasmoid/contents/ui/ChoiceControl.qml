pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "ListUtil.js" as ListUtil

Item {
    id: choiceControl

    required property var control
    property bool isWritable: false
    property bool busy: false
    property bool suppressEmit: false
    property real containerWidth: 0
    property string resolvedLabel: ""
    property font titleFont

    signal valueSubmitted(string controlId, var value, var confirmPrompt, bool expectsReconnect)

    readonly property bool isChoice: Boolean(control && String(control.kind || "") === "choice")
    readonly property bool isSegmentedChoice: isChoice && control && String(control.presentation || "dropdown") === "segmented"
    readonly property bool isDropdownChoice: isChoice && !isSegmentedChoice
    readonly property var choiceOptions: isChoice ? ListUtil.toList(control ? control.options : null) : []
    readonly property bool hasChoiceOptions: choiceOptions.length > 0
    readonly property var selectedChoiceObj: {
        if (!isChoice || !control) {
            return null;
        }
        const cur = String(control.value ?? "");
        for (let i = 0; i < choiceOptions.length; ++i) {
            if (String(choiceOptions[i].value) === cur) {
                return choiceOptions[i];
            }
        }
        return null;
    }
    readonly property string selectedChoiceLabel: selectedChoiceObj
        ? String(selectedChoiceObj.label || "")
        : (control && control.value !== undefined && control.value !== null ? String(control.value) : "—")
    readonly property string selectedChoiceHint: (selectedChoiceObj && selectedChoiceObj.hint)
        ? String(selectedChoiceObj.hint)
        : ""
    readonly property string selectedChoiceIcon: (selectedChoiceObj && selectedChoiceObj.icon)
        ? String(selectedChoiceObj.icon)
        : ""
    readonly property bool choiceStacked: isDropdownChoice && containerWidth > 0
        && (titleMetrics.advanceWidth + choiceValueMetrics.advanceWidth + Kirigami.Units.gridUnit * 4 > containerWidth)

    implicitWidth: choiceButton.implicitWidth
    implicitHeight: choiceButton.implicitHeight

    function computedChoiceMenuWidth() {
        let maxText = 0;
        for (let i = 0; i < choiceOptions.length; ++i) {
            measureMetrics.text = String(choiceOptions[i].label || "");
            maxText = Math.max(maxText, Math.ceil(measureMetrics.advanceWidth));
            const hint = choiceOptions[i].hint ? String(choiceOptions[i].hint) : "";
            if (hint.length > 0) {
                hintMeasureMetrics.text = hint;
                maxText = Math.max(maxText, Math.ceil(hintMeasureMetrics.advanceWidth));
            }
        }
        return maxText + Kirigami.Units.iconSizes.small + Kirigami.Units.gridUnit * 3;
    }

    function openChoiceMenu() {
        if (!isDropdownChoice || !isWritable || !hasChoiceOptions) {
            return;
        }
        if (choiceMenu.visible) {
            choiceMenu.close();
            return;
        }
        const desiredWidth = Math.max(choiceButton.width, computedChoiceMenuWidth());
        const maxWidth = Math.max(choiceButton.width, containerWidth > 0 ? containerWidth : desiredWidth);
        const finalWidth = Math.min(desiredWidth, maxWidth);
        choiceMenu.targetWidth = finalWidth;
        choiceMenu.width = finalWidth;
        const xOffset = choiceStacked ? 0 : Math.min(0, choiceButton.width - finalWidth);
        choiceMenu.popup(choiceButton, xOffset, choiceButton.height);
    }

    function closeMenu() {
        if (choiceMenu.visible) {
            choiceMenu.close();
        }
    }

    onControlChanged: closeMenu()
    onBusyChanged: {
        if (busy) {
            closeMenu();
        }
    }

    TextMetrics {
        id: titleMetrics
        font: choiceControl.titleFont
        text: choiceControl.resolvedLabel
    }

    TextMetrics {
        id: choiceValueMetrics
        font: choiceButtonLabel.font
        text: choiceControl.selectedChoiceLabel
    }

    TextMetrics {
        id: measureMetrics
        font: choiceButtonLabel.font
    }

    TextMetrics {
        id: hintMeasureMetrics
        font.family: choiceButtonLabel.font.family
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.ToolButton {
        id: choiceButton
        objectName: "choiceButton"
        anchors.fill: parent
        flat: true
        enabled: choiceControl.isWritable && choiceControl.hasChoiceOptions
        Kirigami.MnemonicData.enabled: false
        Accessible.name: choiceControl.resolvedLabel + ": " + choiceControl.selectedChoiceLabel
        Accessible.role: Accessible.ComboBox

        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                visible: choiceControl.selectedChoiceIcon.length > 0
                source: choiceControl.selectedChoiceIcon
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Layout.preferredWidth
                Layout.alignment: Qt.AlignVCenter
            }

            PlasmaComponents3.Label {
                id: choiceButtonLabel
                objectName: "choiceButtonLabel"
                Layout.fillWidth: choiceControl.choiceStacked
                Layout.alignment: Qt.AlignVCenter
                text: choiceControl.selectedChoiceLabel
                wrapMode: Text.WordWrap
                horizontalAlignment: choiceControl.choiceStacked ? Text.AlignLeft : Text.AlignRight
                opacity: choiceButton.enabled ? 1.0 : 0.7
            }

            Kirigami.Icon {
                source: "go-down"
                Layout.preferredWidth: Math.max(10, Math.round(Kirigami.Units.iconSizes.small * 0.75))
                Layout.preferredHeight: Layout.preferredWidth
                Layout.alignment: Qt.AlignVCenter
                opacity: choiceButton.enabled ? 0.85 : 0.45
            }
        }

        onClicked: choiceControl.openChoiceMenu()
    }

    PlasmaComponents3.Menu {
        id: choiceMenu
        objectName: "choiceMenu"
        property real targetWidth: 0

        Instantiator {
            id: choiceInstantiator
            model: choiceControl.isDropdownChoice ? choiceControl.choiceOptions : []

            delegate: PlasmaComponents3.MenuItem {
                id: menuEntry
                required property var modelData
                required property int index

                readonly property bool isCurrent: choiceControl.control !== null
                    && String(modelData.value) === String(choiceControl.control.value ?? "")
                readonly property string itemLabel: String(modelData.label || "")
                readonly property string itemHint: modelData.hint ? String(modelData.hint) : ""
                readonly property string itemIcon: modelData.icon ? String(modelData.icon) : ""
                readonly property real menuInnerWidth: choiceMenu.targetWidth > 0
                    ? Math.max(
                        Kirigami.Units.gridUnit * 10,
                        choiceMenu.targetWidth - choiceMenu.leftPadding - choiceMenu.rightPadding
                    )
                    : Kirigami.Units.gridUnit * 16
                readonly property real textColumnWidth: Math.max(
                    Kirigami.Units.gridUnit * 8,
                    menuInnerWidth - leftPadding - rightPadding
                        - Kirigami.Units.iconSizes.small
                        - (itemIcon.length > 0 ? (Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing) : 0)
                        - Kirigami.Units.smallSpacing
                )

                objectName: "choiceMenuItem_" + index
                text: itemLabel
                Kirigami.MnemonicData.enabled: false
                Accessible.name: itemHint.length > 0 ? (itemLabel + " — " + itemHint) : itemLabel
                topPadding: Kirigami.Units.smallSpacing
                bottomPadding: Kirigami.Units.smallSpacing
                leftPadding: Kirigami.Units.smallSpacing
                rightPadding: Kirigami.Units.smallSpacing
                implicitHeight: Math.max(Kirigami.Units.iconSizes.small, menuTextCol.implicitHeight)
                    + topPadding + bottomPadding

                contentItem: Item {
                    id: menuEntryContent
                    implicitWidth: menuEntry.menuInnerWidth - menuEntry.leftPadding - menuEntry.rightPadding
                    implicitHeight: Math.max(menuCheckIcon.height, menuTextCol.implicitHeight)

                    Kirigami.Icon {
                        id: menuCheckIcon
                        source: "checkmark"
                        width: Kirigami.Units.iconSizes.small
                        height: Kirigami.Units.iconSizes.small
                        anchors.left: parent.left
                        anchors.top: menuEntry.itemHint.length > 0 ? parent.top : undefined
                        anchors.verticalCenter: menuEntry.itemHint.length > 0 ? undefined : parent.verticalCenter
                        color: Kirigami.Theme.highlightColor
                        opacity: menuEntry.isCurrent ? 1 : 0
                    }

                    Kirigami.Icon {
                        id: menuOptionIcon
                        visible: menuEntry.itemIcon.length > 0
                        source: menuEntry.itemIcon
                        width: Kirigami.Units.iconSizes.small
                        height: Kirigami.Units.iconSizes.small
                        x: menuCheckIcon.width + Kirigami.Units.smallSpacing
                        anchors.top: menuEntry.itemHint.length > 0 ? parent.top : undefined
                        anchors.verticalCenter: menuEntry.itemHint.length > 0 ? undefined : parent.verticalCenter
                    }

                    Column {
                        id: menuTextCol
                        x: menuCheckIcon.width + Kirigami.Units.smallSpacing
                            + (menuEntry.itemIcon.length > 0 ? (Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing) : 0)
                        width: menuEntry.textColumnWidth
                        spacing: 2

                        PlasmaComponents3.Label {
                            objectName: "choiceMenuItemLabel_" + menuEntry.index
                            width: menuTextCol.width
                            text: menuEntry.itemLabel
                            font.weight: menuEntry.isCurrent ? Font.DemiBold : Font.Normal
                            color: menuEntry.isCurrent ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                            wrapMode: Text.WordWrap
                        }

                        PlasmaComponents3.Label {
                            objectName: "choiceMenuItemHint_" + menuEntry.index
                            visible: menuEntry.itemHint.length > 0
                            width: menuTextCol.width
                            text: menuEntry.itemHint
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            color: Kirigami.Theme.textColor
                            opacity: 0.72
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                onTriggered: {
                    if (!choiceControl.suppressEmit
                            && choiceControl.isWritable
                            && String(modelData.value) !== String(choiceControl.control.value ?? "")) {
                        choiceControl.valueSubmitted(
                            String(choiceControl.control.id),
                            String(modelData.value),
                            modelData.confirm || choiceControl.control.confirm || null,
                            Boolean(choiceControl.control.expectsReconnect)
                        );
                    }
                }
            }

            onObjectAdded: function (index, object) {
                choiceMenu.insertItem(index, object);
            }
            onObjectRemoved: function (index, object) {
                choiceMenu.removeItem(object);
            }
        }
    }
}
