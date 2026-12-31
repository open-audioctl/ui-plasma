pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

Rectangle {
    id: progressCard
    objectName: "progressCard"

    required property var control
    property string resolvedLabel: ""

    signal cancelActionTriggered(string cancelActionId)

    readonly property string progressState: (control && control.state) ? String(control.state) : "idle"
    readonly property bool progressRunning: progressState === "running"

    implicitHeight: progressCol.implicitHeight + Kirigami.Units.mediumSpacing * 2
    radius: Kirigami.Units.cornerRadius
    color: progressState === "failed"
        ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.10)
        : progressState === "completed"
            ? Qt.alpha(Kirigami.Theme.positiveTextColor, 0.10)
            : progressRunning
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.10)
                : Qt.alpha(Kirigami.Theme.textColor, 0.04)
    border.width: 1
    border.color: progressState === "failed"
        ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.45)
        : progressState === "completed"
            ? Qt.alpha(Kirigami.Theme.positiveTextColor, 0.45)
            : progressRunning
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.45)
                : Qt.alpha(Kirigami.Theme.textColor, 0.10)

    ColumnLayout {
        id: progressCol
        anchors.fill: parent
        anchors.margins: Kirigami.Units.mediumSpacing
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.BusyIndicator {
                visible: progressCard.progressRunning
                running: visible
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
            }

            Kirigami.Icon {
                visible: !progressCard.progressRunning
                source: progressCard.progressState === "completed"
                    ? "emblem-checked"
                    : progressCard.progressState === "failed"
                        ? "dialog-error"
                        : progressCard.progressState === "cancelled"
                            ? "dialog-cancel"
                            : "dialog-information"
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 1

                PlasmaComponents3.Label {
                    objectName: "progressStageLabel"
                    Layout.fillWidth: true
                    visible: Boolean(progressCard.control && progressCard.control.stageTitle)
                    text: (progressCard.control && progressCard.control.stageTitle)
                        ? String(progressCard.control.stageTitle)
                        : ""
                    font.weight: Font.DemiBold
                    color: progressCard.progressRunning ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                    wrapMode: Text.WordWrap
                }

                PlasmaComponents3.Label {
                    objectName: "progressStepLabel"
                    Layout.fillWidth: true
                    text: (progressCard.control && progressCard.control.stepText)
                        ? String(progressCard.control.stepText)
                        : progressCard.resolvedLabel
                    font.weight: (progressCard.control && progressCard.control.stageTitle)
                        ? Font.Normal
                        : Font.DemiBold
                    wrapMode: Text.WordWrap
                }
            }

            PlasmaComponents3.Label {
                objectName: "progressPercentLabel"
                visible: progressCard.progressRunning
                text: ((progressCard.control && typeof progressCard.control.percent === "number")
                    ? progressCard.control.percent
                    : 0) + "%"
                font.family: "monospace"
                font.weight: Font.DemiBold
            }
        }

        PlasmaComponents3.ProgressBar {
            objectName: "progressBar"
            Layout.fillWidth: true
            visible: progressCard.progressRunning
            from: 0
            to: 100
            value: (progressCard.control && typeof progressCard.control.percent === "number")
                ? progressCard.control.percent
                : 0
        }

        RowLayout {
            Layout.fillWidth: true
            visible: Boolean(progressCard.control && progressCard.control.detail)
                || Boolean(progressCard.control && progressCard.control.cancellable === true
                    && progressCard.control.cancelActionId && progressCard.control.cancelLabel)
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                objectName: "progressDetailLabel"
                Layout.fillWidth: true
                visible: Boolean(progressCard.control && progressCard.control.detail)
                text: (progressCard.control && progressCard.control.detail)
                    ? String(progressCard.control.detail)
                    : ""
                font: Kirigami.Theme.smallFont
                opacity: 0.78
                wrapMode: Text.WordWrap
            }

            PlasmaComponents3.Button {
                objectName: "progressCancelButton"
                visible: Boolean(progressCard.control && progressCard.control.cancellable === true
                    && progressCard.control.cancelActionId && progressCard.control.cancelLabel)
                text: (progressCard.control && progressCard.control.cancelLabel)
                    ? String(progressCard.control.cancelLabel)
                    : ""
                icon.name: "dialog-cancel"
                flat: true
                onClicked: {
                    if (progressCard.control && progressCard.control.cancelActionId) {
                        progressCard.cancelActionTriggered(String(progressCard.control.cancelActionId));
                    }
                }
            }
        }

        PlasmaComponents3.Label {
            objectName: "progressErrorLabel"
            Layout.fillWidth: true
            visible: Boolean(progressCard.control && progressCard.control.error)
            text: (progressCard.control && progressCard.control.error)
                ? String(progressCard.control.error)
                : ""
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.negativeTextColor
            wrapMode: Text.WordWrap
        }
    }
}
