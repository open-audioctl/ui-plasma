pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "I18n.js" as I18n
import "ListUtil.js" as ListUtil

Item {
    id: tip

    required property Sound sound
    property var snapshot: null
    property bool showDevice: true
    property bool wheelChangesMicWithShift: true
    property int middleClickAction: 0
    property ShellTranslations translations: null

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    readonly property int minCardWidth: Kirigami.Units.gridUnit * 16
    readonly property int maxCardWidth: Kirigami.Units.gridUnit * 22
    readonly property int pad: Kirigami.Units.largeSpacing
    readonly property int iconColumnWidth: Kirigami.Units.iconSizes.smallMedium
    readonly property int smallIconInset: Math.round((iconColumnWidth - Kirigami.Units.iconSizes.small) / 2)

    readonly property var activeOutput: sound.output
    readonly property var activeInput: sound.input
    readonly property int outputPercent: activeOutput ? sound.percent(activeOutput) : 0
    readonly property int inputPercent: activeInput ? sound.percent(activeInput) : 0
    readonly property bool outputMuted: Boolean(activeOutput?.muted)
    readonly property bool inputMuted: Boolean(activeInput?.muted)
    readonly property bool outputOverdrive: !outputMuted && outputPercent > 100
    readonly property bool inputOverdrive: !inputMuted && inputPercent > 100
    readonly property string outputName: activeOutput ? String(activeOutput.description || "") : ""

    readonly property string deviceName: (snapshot && snapshot.device) ? String(snapshot.device.displayName || "") : ""
    readonly property string deviceIcon: (snapshot && snapshot.device && snapshot.device.visual && snapshot.device.visual.themeIcon)
        ? String(snapshot.device.visual.themeIcon)
        : "audio-headphones"
    readonly property string deviceSubtitle: (snapshot && snapshot.subtitle) ? String(snapshot.subtitle) : ""
    readonly property var visibleMetrics: {
        if (!snapshot || !showDevice) {
            return [];
        }
        const raw = ListUtil.toList(snapshot.metrics);
        const out = [];
        for (let i = 0; i < raw.length; ++i) {
            const m = raw[i];
            if (m && m.state !== "unavailable") {
                out.push(m);
            }
        }
        return out;
    }
    readonly property var updateNotices: {
        if (!snapshot || !showDevice) {
            return [];
        }
        const raw = ListUtil.toList(snapshot.notices);
        const out = [];
        for (let i = 0; i < raw.length; ++i) {
            if (raw[i] && raw[i].category === "update_available" && raw[i].text) {
                out.push(String(raw[i].text));
            }
        }
        return out;
    }
    readonly property bool deviceNameDuplicatesOutput: deviceName.length > 0
        && outputName.length > 0
        && outputName.toLowerCase().indexOf(deviceName.toLowerCase()) !== -1
    readonly property bool showDeviceHeading: deviceName.length > 0 && !deviceNameDuplicatesOutput
    readonly property bool hasDeviceSection: Boolean(snapshot) && showDevice && (
        showDeviceHeading
        || visibleMetrics.length > 0
        || deviceSubtitle.length > 0
        || updateNotices.length > 0
    )

    readonly property string wheelHint: wheelChangesMicWithShift
        ? tr("Wheel — volume, Shift + wheel — microphone", "Колесо — громкость, Shift + колесо — микрофон")
        : tr("Wheel — volume", "Колесо — громкость")
    readonly property string middleHint: middleClickAction === 1
        ? tr("Middle click — cycle primary device mode", "Средняя кнопка — переключить основной режим")
        : middleClickAction === 2
            ? tr("Middle click — mute/unmute microphone", "Средняя кнопка — вкл./выкл. микрофон")
            : tr("Middle click — mute/unmute output", "Средняя кнопка — вкл./выкл. звук")

    implicitWidth: Math.min(maxCardWidth, Math.max(minCardWidth, Math.ceil(mainLayout.implicitWidth + pad * 2)))
    implicitHeight: Math.ceil(mainLayout.implicitHeight + pad * 2)

    LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false

    ColumnLayout {
        id: mainLayout
        anchors.fill: parent
        anchors.margins: tip.pad
        spacing: Kirigami.Units.smallSpacing * 1.5

        // ── Audio Output & Microphone ──
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    source: tip.sound.icon
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Layout.preferredWidth
                    color: tip.outputMuted ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                }

                PC.Label {
                    objectName: "tooltip-output-name"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: tip.outputName.length > 0
                        ? tip.outputName
                        : tip.tr("No output device", "Нет устройства вывода")
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                PC.Label {
                    objectName: "tooltip-output-value"
                    visible: Boolean(tip.activeOutput)
                    text: tip.outputMuted ? tip.tr("Muted", "Без звука") : (tip.outputPercent + "%")
                    font.weight: Font.DemiBold
                    color: (tip.outputMuted || tip.outputOverdrive)
                        ? Kirigami.Theme.negativeTextColor
                        : Kirigami.Theme.textColor
                }
            }

            RowLayout {
                objectName: "tooltip-mic-row"
                Layout.fillWidth: true
                visible: Boolean(tip.activeInput)
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    source: tip.sound.iconFor(tip.activeInput, true)
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Layout.preferredWidth
                    Layout.leftMargin: tip.smallIconInset
                    Layout.rightMargin: tip.smallIconInset
                    color: tip.inputMuted ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                    opacity: tip.inputMuted ? 1.0 : 0.82
                }

                PC.Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: tip.tr("Microphone", "Микрофон")
                    font: Kirigami.Theme.smallFont
                    opacity: 0.82
                    elide: Text.ElideRight
                }

                PC.Label {
                    objectName: "tooltip-mic-value"
                    text: tip.inputMuted ? tip.tr("Muted", "Выключен") : (tip.inputPercent + "%")
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: Font.DemiBold
                    color: (tip.inputMuted || tip.inputOverdrive)
                        ? Kirigami.Theme.negativeTextColor
                        : Kirigami.Theme.textColor
                    opacity: (tip.inputMuted || tip.inputOverdrive) ? 1.0 : 0.86
                }
            }
        }

        // ── Connected Device Status ──
        Kirigami.Separator {
            Layout.fillWidth: true
            visible: tip.hasDeviceSection
            opacity: 0.65
        }

        ColumnLayout {
            objectName: "tooltip-device-section"
            Layout.fillWidth: true
            visible: tip.hasDeviceSection
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                objectName: "tooltip-device-heading"
                Layout.fillWidth: true
                visible: tip.showDeviceHeading
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    source: tip.deviceIcon
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Layout.preferredWidth
                    Layout.leftMargin: tip.smallIconInset
                    Layout.rightMargin: tip.smallIconInset
                    opacity: 0.88
                }

                PC.Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: tip.deviceName
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                objectName: "tooltip-metrics-row"
                Layout.fillWidth: true
                visible: tip.visibleMetrics.length > 0
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: tip.visibleMetrics

                    delegate: Rectangle {
                        id: pill
                        required property var modelData
                        readonly property string mKind: modelData ? String(modelData.kind || "status") : "status"
                        readonly property string mState: modelData ? String(modelData.state || "normal") : "normal"
                        readonly property bool isBattery: mKind === "battery"
                        readonly property bool isCached: mState === "cached"
                        readonly property bool isCharging: isBattery && (mState === "charging" || modelData.charging === true)
                        readonly property bool hasPercent: modelData && typeof modelData.percent === "number"
                        readonly property bool isLow: mState === "low" || (isBattery && hasPercent && modelData.percent <= 20)

                        Layout.fillWidth: tip.visibleMetrics.length > 1
                        implicitWidth: pillRow.implicitWidth + Kirigami.Units.mediumSpacing * 2
                        implicitHeight: pillRow.implicitHeight + Kirigami.Units.smallSpacing * 1.75
                        radius: Kirigami.Units.cornerRadius * 1.25
                        color: Qt.alpha(Kirigami.Theme.textColor, isCached ? 0.03 : 0.06)
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.textColor, isCached ? 0.08 : 0.14)
                        opacity: isCached ? 0.76 : 1.0

                        RowLayout {
                            id: pillRow
                            anchors.centerIn: parent
                            spacing: Math.round(Kirigami.Units.smallSpacing * 0.85)

                            PC.Label {
                                visible: tip.visibleMetrics.length > 1 && Boolean(pill.modelData && pill.modelData.shortLabel)
                                text: pill.modelData ? String(pill.modelData.shortLabel || "") : ""
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.weight: Font.DemiBold
                                opacity: 0.78
                            }

                            BatteryGauge {
                                visible: pill.isBattery
                                percent: pill.hasPercent ? pill.modelData.percent : null
                                charging: pill.isCharging
                                unavailable: false
                                lowState: pill.isLow
                                gaugeWidth: 16
                                gaugeHeight: 9
                                chargingObjectName: "tooltip-charging-" + String(pill.modelData ? pill.modelData.id : "")
                            }

                            PC.Label {
                                text: pill.modelData ? String(pill.modelData.valueText || "—") : "—"
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.weight: pill.isCached ? Font.Normal : Font.DemiBold
                                color: pill.isLow ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                            }

                            PC.Label {
                                visible: pill.isCached
                                text: "(" + tip.tr("cached", "кеш") + ")"
                                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                opacity: 0.72
                            }
                        }
                    }
                }
            }

            PC.Label {
                objectName: "tooltip-device-subtitle"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                visible: tip.deviceSubtitle.length > 0
                text: tip.deviceSubtitle
                font: Kirigami.Theme.smallFont
                opacity: 0.72
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            Repeater {
                model: tip.updateNotices

                delegate: RowLayout {
                    id: noticeRow
                    required property string modelData
                    objectName: "tooltip-update-notice"
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: "system-software-update"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Layout.preferredWidth
                        Layout.leftMargin: tip.smallIconInset
                        Layout.rightMargin: tip.smallIconInset
                        color: Kirigami.Theme.positiveTextColor
                    }

                    PC.Label {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: noticeRow.modelData
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.positiveTextColor
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }

        // ── Controls Hint Footer ──
        Kirigami.Separator {
            Layout.fillWidth: true
            opacity: 0.65
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            PC.Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: tip.wheelHint
                font: Kirigami.Theme.smallFont
                opacity: 0.6
                wrapMode: Text.WordWrap
            }

            PC.Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: tip.middleHint
                font: Kirigami.Theme.smallFont
                opacity: 0.6
                wrapMode: Text.WordWrap
            }
        }
    }
}
