pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.extras as PlasmaExtras
import "I18n.js" as I18n
import "ListUtil.js" as ListUtil
import "RgbColor.js" as RgbColor

ColumnLayout {
    id: sectionView

    property var sectionDescriptor: null
    property var sectionSnapshot: null
    property bool busy: false
    property string errorText: ""
    property ShellTranslations translations: null

    signal sectionRequested(string sectionId)
    signal editColor(var group)
    signal controlChangeRequested(string controlId, var value, var confirmPrompt, bool expectsReconnect)
    signal actionTriggered(string actionId, var args, var confirmPrompt, bool expectsReconnect)
    signal cancelActionTriggered(string cancelActionId)

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    readonly property var notices: ListUtil.toList(sectionSnapshot ? sectionSnapshot.notices : null)
    readonly property var groups: ListUtil.toList(sectionSnapshot?.groups).map(RgbColor.decorateGroup)
    readonly property bool isEmpty: sectionSnapshot !== null && notices.length === 0 && groups.length === 0

    spacing: Kirigami.Units.mediumSpacing

    PC.BusyIndicator {
        objectName: "section-loading-spinner"
        Layout.alignment: Qt.AlignHCenter
        visible: sectionView.sectionDescriptor !== null && sectionView.sectionSnapshot === null && sectionView.errorText.length === 0
        running: visible
    }

    PlasmaExtras.PlaceholderMessage {
        objectName: "section-empty-placeholder"
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.largeSpacing
        visible: sectionView.isEmpty
        iconName: (sectionView.sectionDescriptor && sectionView.sectionDescriptor.icon)
            ? String(sectionView.sectionDescriptor.icon)
            : "audio-headphones"
        text: sectionView.tr("No controls available", "Нет доступных настроек")
        explanation: sectionView.tr(
            "This section currently exposes no controls for this device.",
            "Для этого устройства в данном разделе сейчас нет доступных параметров."
        )
    }

    // Section Notices (emitted order)
    Repeater {
        model: sectionView.notices

        delegate: NoticeBanner {
            required property var modelData
            Layout.fillWidth: true
            notice: modelData
            busy: sectionView.busy
            onSectionRequested: function (sectionId) {
                sectionView.sectionRequested(sectionId);
            }
            onActionTriggered: function (actionId, confirmPrompt) {
                sectionView.actionTriggered(actionId, {}, confirmPrompt, false);
            }
        }
    }

    // Control Groups (emitted order)
    Repeater {
        model: sectionView.groups

        delegate: Item {
            id: groupDelegate
            required property var modelData
            readonly property string groupTitle: (modelData && modelData.title) ? String(modelData.title) : ""
            readonly property var rgb: modelData.rgb || null
            readonly property bool isCard: groupTitle.length > 0 || rgb !== null
            readonly property var controls: ListUtil.toList(modelData ? modelData.controls : null)

            objectName: "control-group-" + String(modelData && modelData.id ? modelData.id : "")
            Layout.fillWidth: true
            implicitHeight: isCard ? cardColOuter.implicitHeight : flatCol.implicitHeight

            ColumnLayout {
                id: cardColOuter
                visible: groupDelegate.isCard
                width: parent.width
                spacing: Kirigami.Units.smallSpacing

                PlasmaExtras.ListSectionHeader {
                    Layout.fillWidth: true
                    label: groupDelegate.groupTitle
                    visible: groupDelegate.groupTitle.length > 0
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: cardInnerCol.implicitHeight + Kirigami.Units.mediumSpacing * 2
                    radius: Kirigami.Units.cornerRadius * 1.5
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.08)

                    ColumnLayout {
                        id: cardInnerCol
                        anchors.fill: parent
                        anchors.margins: Kirigami.Units.mediumSpacing
                        spacing: Kirigami.Units.mediumSpacing

                        PC.Button {
                            objectName: "edit-color-" + (groupDelegate.rgb?.prefix || "")
                            visible: groupDelegate.rgb !== null
                            enabled: !sectionView.busy
                            Layout.fillWidth: true
                            text: sectionView.tr("Edit color", "Выбрать цвет")
                            onClicked: sectionView.editColor(groupDelegate.modelData)
                            contentItem: RowLayout {
                                Rectangle {
                                    Layout.preferredWidth: Kirigami.Units.gridUnit
                                    Layout.preferredHeight: Kirigami.Units.gridUnit
                                    radius: Kirigami.Units.cornerRadius
                                    color: groupDelegate.rgb?.hex || "transparent"
                                    border.color: Kirigami.Theme.disabledTextColor
                                }
                                PC.Label {
                                    Layout.fillWidth: true
                                    text: sectionView.tr("Edit color", "Выбрать цвет")
                                }
                                PC.Label {
                                    objectName: "color-preview-hex"
                                    font.family: "monospace"
                                    text: (groupDelegate.rgb?.hex || "").toUpperCase()
                                }
                            }
                        }

                        Repeater {
                            model: groupDelegate.isCard ? groupDelegate.controls : []

                            delegate: ColumnLayout {
                                id: titledCtrlRow
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                spacing: Kirigami.Units.mediumSpacing

                                Kirigami.Separator {
                                    Layout.fillWidth: true
                                    visible: titledCtrlRow.index > 0
                                    opacity: 0.45
                                }

                                ControlEditor {
                                    objectName: "control-" + String(titledCtrlRow.modelData.id || "")
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    control: titledCtrlRow.modelData
                                    busy: sectionView.busy
                                    translations: sectionView.translations
                                    onValueSubmitted: function (controlId, value, confirmPrompt, expectsReconnect) {
                                        if (groupDelegate.rgb && titledCtrlRow.modelData.kind === "choice"
                                                && controlId === groupDelegate.rgb.prefix + "_preset" && value === "custom") {
                                            sectionView.editColor(groupDelegate.modelData);
                                            return;
                                        }
                                        sectionView.controlChangeRequested(controlId, value, confirmPrompt, expectsReconnect);
                                    }
                                    onActionTriggered: function (actionId, args, confirmPrompt, expectsReconnect) {
                                        sectionView.actionTriggered(actionId, args, confirmPrompt, expectsReconnect);
                                    }
                                    onCancelActionTriggered: function (cancelActionId) {
                                        sectionView.cancelActionTriggered(cancelActionId);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                id: flatCol
                visible: !groupDelegate.isCard
                width: parent.width
                spacing: Kirigami.Units.mediumSpacing

                Repeater {
                    model: !groupDelegate.isCard ? groupDelegate.controls : []

                    delegate: ColumnLayout {
                        id: flatCtrlRow
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.mediumSpacing

                        Kirigami.Separator {
                            Layout.fillWidth: true
                            visible: flatCtrlRow.index > 0
                            opacity: 0.45
                        }

                        ControlEditor {
                            objectName: "control-" + String(flatCtrlRow.modelData.id || "")
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            control: flatCtrlRow.modelData
                            busy: sectionView.busy
                            translations: sectionView.translations
                            onValueSubmitted: function (controlId, value, confirmPrompt, expectsReconnect) {
                                sectionView.controlChangeRequested(controlId, value, confirmPrompt, expectsReconnect);
                            }
                            onActionTriggered: function (actionId, args, confirmPrompt, expectsReconnect) {
                                sectionView.actionTriggered(actionId, args, confirmPrompt, expectsReconnect);
                            }
                            onCancelActionTriggered: function (cancelActionId) {
                                sectionView.cancelActionTriggered(cancelActionId);
                            }
                        }
                    }
                }
            }
        }
    }
}
