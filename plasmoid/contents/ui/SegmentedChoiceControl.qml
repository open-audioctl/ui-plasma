pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

RowLayout {
    id: segmentedRow
    objectName: "choiceSegmentedRow"

    required property var control
    property var options: []
    property bool isWritable: false
    property bool suppressEmit: false

    signal valueSubmitted(string controlId, var value, var confirmPrompt, bool expectsReconnect)

    uniformCellSizes: true
    spacing: Kirigami.Units.smallSpacing

    Repeater {
        model: segmentedRow.visible ? segmentedRow.options : []

        PlasmaComponents3.Button {
            id: segBtn
            required property var modelData
            required property int index

            readonly property bool hasIcon: Boolean(modelData.icon && String(modelData.icon).length > 0)
            readonly property color ink: checked ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor

            objectName: "choiceSegment_" + String(modelData.value)
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            implicitHeight: Math.max(hasIcon ? 44 : 34, segCol.implicitHeight + topPadding + bottomPadding)
            padding: Kirigami.Units.smallSpacing
            checked: segmentedRow.control !== null
                && String(segmentedRow.control.value ?? "") === String(modelData.value)
            highlighted: checked
            enabled: segmentedRow.isWritable
            Accessible.name: String(modelData.label || "")
            PlasmaComponents3.ToolTip.text: modelData.hint
                ? String(modelData.hint)
                : (segmentedRow.control && segmentedRow.control.hint
                    ? String(segmentedRow.control.hint)
                    : String(modelData.label || ""))
            PlasmaComponents3.ToolTip.visible: hovered || visualFocus
            PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay

            onClicked: {
                if (!checked && !segmentedRow.suppressEmit && segmentedRow.isWritable) {
                    segmentedRow.valueSubmitted(
                        String(segmentedRow.control.id),
                        String(modelData.value),
                        modelData.confirm || segmentedRow.control.confirm || null,
                        Boolean(segmentedRow.control.expectsReconnect)
                    );
                }
            }

            contentItem: ColumnLayout {
                id: segCol
                spacing: 2

                Kirigami.Icon {
                    visible: segBtn.hasIcon
                    source: segBtn.hasIcon ? String(segBtn.modelData.icon) : ""
                    color: segBtn.ink
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Layout.preferredWidth
                }

                PlasmaComponents3.Label {
                    objectName: "choiceSegmentLabel_" + String(segBtn.modelData.value)
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    text: String(segBtn.modelData.label || "")
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: segBtn.checked ? Font.DemiBold : Font.Normal
                    color: segBtn.ink
                }
            }
        }
    }
}
