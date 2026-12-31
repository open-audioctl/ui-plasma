pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "I18n.js" as I18n
import "ListUtil.js" as ListUtil

ColumnLayout {
    id: overview

    required property var snapshot
    property string artworkSource: ""
    property bool showArtwork: true
    property bool showInlineControls: true
    property bool showUpdateBanner: true
    property bool busy: false
    property var switcherDevices: []
    property ShellTranslations translations: null

    signal sectionRequested(string sectionId, bool fromHub)
    signal settingsHubRequested()
    signal deviceSwitchRequested(string deviceId)
    signal controlChangeRequested(string controlId, var value, var confirmPrompt, bool expectsReconnect)
    signal actionTriggered(string actionId, var args, var confirmPrompt, bool expectsReconnect)
    signal cancelActionTriggered(string cancelActionId)

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    readonly property var descriptor: snapshot ? (snapshot.device || null) : null
    readonly property string deviceId: descriptor ? String(descriptor.id || "") : ""
    readonly property string themeIcon: (descriptor && descriptor.visual && descriptor.visual.themeIcon)
        ? String(descriptor.visual.themeIcon)
        : "audio-headphones"
    readonly property var metrics: ListUtil.toList(snapshot ? snapshot.metrics : null)
    readonly property bool singleInlineBattery: metrics.length === 1 && String(metrics[0].kind) === "battery"
    readonly property bool showMetricsRow: metrics.length > 1 || (metrics.length === 1 && !singleInlineBattery)
    readonly property var sections: ListUtil.toList(snapshot ? snapshot.sections : null)
    readonly property bool hasSections: sections.length > 0
    readonly property bool hasSectionBadge: sections.some(function (s) {
        return Boolean(s && s.badge === true);
    })
    readonly property string primaryChoiceId: (snapshot && snapshot.primaryChoiceId)
        ? String(snapshot.primaryChoiceId)
        : ""
    readonly property var visibleQuickControls: {
        const list = ListUtil.toList(snapshot ? snapshot.quickControls : null);
        if (showInlineControls) {
            return list;
        }
        if (primaryChoiceId.length === 0) {
            return [];
        }
        return list.filter(function (c) {
            return c && String(c.id) === primaryChoiceId;
        });
    }
    readonly property var visibleNotices: {
        const list = ListUtil.toList(snapshot ? snapshot.notices : null);
        return list.filter(function (n) {
            if (!n) {
                return false;
            }
            if (n.category === "update_available" && !showUpdateBanner) {
                return false;
            }
            return true;
        });
    }

    spacing: Kirigami.Units.mediumSpacing

    // Hero Row: Artwork (zoomed into frame) + Name/Subtitle + Single Battery + Switcher + Gear
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.mediumSpacing

        Item {
            id: artworkFrame
            objectName: "device-artwork-frame"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 2.75
            Layout.preferredHeight: Layout.preferredWidth
            clip: true

            Image {
                id: artworkImage
                objectName: "device-artwork-image"
                anchors.fill: parent
                source: overview.showArtwork ? overview.artworkSource : ""
                visible: overview.showArtwork && overview.artworkSource.length > 0 && status === Image.Ready
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }

            Kirigami.Icon {
                id: artworkIcon
                objectName: "device-artwork-icon"
                anchors.fill: parent
                visible: !artworkImage.visible
                source: overview.themeIcon
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 2

            PC.Label {
                id: deviceNameLabel
                objectName: "device-name"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: overview.descriptor ? String(overview.descriptor.displayName || "") : ""
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            PC.ToolButton {
                id: subtitleShortcut
                objectName: "subtitle-shortcut"
                visible: Boolean(overview.snapshot && overview.snapshot.subtitle && overview.snapshot.subtitleSectionId)
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                flat: true
                leftPadding: 0
                rightPadding: Kirigami.Units.smallSpacing
                topPadding: 1
                bottomPadding: 1
                text: (overview.snapshot && overview.snapshot.subtitle) ? String(overview.snapshot.subtitle) : ""
                Accessible.name: deviceNameLabel.text + ", " + text
                onClicked: {
                    if (overview.snapshot && overview.snapshot.subtitleSectionId) {
                        overview.sectionRequested(String(overview.snapshot.subtitleSectionId), false);
                    }
                }

                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    PC.Label {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        elide: Text.ElideRight
                        text: subtitleShortcut.text
                        font: Kirigami.Theme.smallFont
                        opacity: 0.78
                    }
                    Kirigami.Icon {
                        source: "go-next"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small * 0.8
                        Layout.preferredHeight: Layout.preferredWidth
                        opacity: 0.65
                    }
                }
            }

            PC.Label {
                id: subtitlePlain
                objectName: "subtitle-plain"
                visible: Boolean(overview.snapshot && overview.snapshot.subtitle && !overview.snapshot.subtitleSectionId)
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: (overview.snapshot && overview.snapshot.subtitle) ? String(overview.snapshot.subtitle) : ""
                font: Kirigami.Theme.smallFont
                opacity: 0.78
                elide: Text.ElideRight
            }
        }

        // Single-unit inline battery metric
        RowLayout {
            id: singleBatteryRow
            objectName: "single-battery-metric"
            visible: overview.singleInlineBattery
            readonly property var metric: overview.singleInlineBattery ? overview.metrics[0] : null
            readonly property string mState: metric ? String(metric.state || "unavailable") : "unavailable"
            readonly property bool isCharging: Boolean(metric && (mState === "charging" || metric.charging === true))
            readonly property bool isUnavailable: mState === "unavailable"
            readonly property bool isCached: mState === "cached"
            readonly property bool isLow: !isUnavailable && (mState === "low" || (typeof metric?.percent === "number" && metric.percent <= 20))

            spacing: Kirigami.Units.smallSpacing
            opacity: isUnavailable ? 0.48 : (isCached ? 0.72 : 1.0)

            HoverHandler {
                id: singleBatHover
            }
            PC.ToolTip.visible: singleBatHover.hovered && Boolean(singleBatteryRow.metric && singleBatteryRow.metric.tooltip)
            PC.ToolTip.text: (singleBatteryRow.metric && singleBatteryRow.metric.tooltip)
                ? String(singleBatteryRow.metric.tooltip)
                : ""

            BatteryGauge {
                percent: (singleBatteryRow.metric && typeof singleBatteryRow.metric.percent === "number")
                    ? singleBatteryRow.metric.percent
                    : null
                charging: singleBatteryRow.isCharging
                unavailable: singleBatteryRow.isUnavailable
                lowState: singleBatteryRow.isLow
                gaugeWidth: 24
                gaugeHeight: 12
                chargingObjectName: "charging-state"
            }

            PC.Label {
                objectName: "single-battery-value"
                text: singleBatteryRow.metric ? String(singleBatteryRow.metric.valueText || "—") : "—"
                font.weight: singleBatteryRow.isCached ? Font.Normal : Font.DemiBold
                color: singleBatteryRow.isUnavailable
                    ? Kirigami.Theme.disabledTextColor
                    : singleBatteryRow.isLow
                        ? Kirigami.Theme.negativeTextColor
                        : Kirigami.Theme.textColor
            }
        }

        // Device switcher button
        PC.ToolButton {
            id: deviceSwitcherBtn
            objectName: "device-switcher"
            visible: ListUtil.toList(overview.switcherDevices).length > 1
            flat: true
            text: overview.tr("Select audio device", "Выбрать аудиоустройство")
            icon.name: "go-down"
            display: PC.AbstractButton.IconOnly
            enabled: !overview.busy
            PC.ToolTip.text: text
            PC.ToolTip.visible: hovered
            onClicked: switcherMenu.popup(deviceSwitcherBtn, 0, deviceSwitcherBtn.height)

            PC.Menu {
                id: switcherMenu
                objectName: "device-switcher-menu"
                Instantiator {
                    model: overview.switcherDevices
                    delegate: PC.MenuItem {
                        id: switchEntry
                        required property var modelData
                        text: switchEntry.modelData.device ? String(switchEntry.modelData.device.displayName || switchEntry.modelData.device.id || "") : ""
                        checked: Boolean(switchEntry.modelData.device && String(switchEntry.modelData.device.id) === overview.deviceId)
                        onTriggered: {
                            if (switchEntry.modelData.device && switchEntry.modelData.device.id) {
                                overview.deviceSwitchRequested(String(switchEntry.modelData.device.id));
                            }
                        }
                    }
                    onObjectAdded: function (index, item) {
                        switcherMenu.insertItem(index, item);
                    }
                    onObjectRemoved: function (_index, item) {
                        switcherMenu.removeItem(item);
                    }
                }
            }
        }

        // Settings hub gear button (hidden when device declares no sections)
        PC.ToolButton {
            id: openSettingsButton
            objectName: "open-device-settings"
            visible: overview.hasSections
            flat: true
            icon.name: "configure"
            display: PC.AbstractButton.IconOnly
            text: overview.tr("Device settings", "Настройки устройства")
            PC.ToolTip.text: text
            PC.ToolTip.visible: hovered
            onClicked: overview.settingsHubRequested()

            Rectangle {
                objectName: "hub-section-badge"
                visible: overview.hasSectionBadge
                width: 7
                height: 7
                radius: 3.5
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 4
                color: Kirigami.Theme.positiveTextColor
            }
        }
    }

    // Dedicated Metrics Row (multi-battery L/R/Case, level, or status metrics)
    RowLayout {
        id: metricsRow
        objectName: "metrics-row"
        Layout.fillWidth: true
        visible: overview.showMetricsRow
        uniformCellSizes: overview.metrics.length <= 3
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: overview.showMetricsRow ? overview.metrics : []

            delegate: MetricTile {
                required property var modelData
                objectName: "metric-" + String(modelData.id || "")
                Layout.fillWidth: true
                metric: modelData
            }
        }
    }

    // Quick Controls (in emitted order; primaryChoiceId always visible, others gated by showInlineControls)
    ColumnLayout {
        id: quickControlsCol
        objectName: "quick-controls"
        Layout.fillWidth: true
        visible: overview.visibleQuickControls.length > 0
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: overview.visibleQuickControls

            delegate: ControlEditor {
                id: quickCtrlDelegate
                required property var modelData
                objectName: "control-" + String(quickCtrlDelegate.modelData.id || "")
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                control: quickCtrlDelegate.modelData
                busy: overview.busy
                compactSegmented: String(quickCtrlDelegate.modelData.id || "") === overview.primaryChoiceId
                translations: overview.translations
                onValueSubmitted: function (controlId, value, confirmPrompt, expectsReconnect) {
                    overview.controlChangeRequested(controlId, value, confirmPrompt, expectsReconnect);
                }
                onActionTriggered: function (actionId, args, confirmPrompt, expectsReconnect) {
                    overview.actionTriggered(actionId, args, confirmPrompt, expectsReconnect);
                }
                onCancelActionTriggered: function (cancelActionId) {
                    overview.cancelActionTriggered(cancelActionId);
                }
            }
        }
    }

    // Device Overview Notices (in emitted order; update_available gated by showUpdateBanner)
    Repeater {
        model: overview.visibleNotices

        delegate: NoticeBanner {
            id: overviewNoticeDelegate
            required property var modelData
            Layout.fillWidth: true
            notice: overviewNoticeDelegate.modelData
            busy: overview.busy
            onSectionRequested: function (sectionId) {
                overview.sectionRequested(sectionId, false);
            }
            onActionTriggered: function (actionId, confirmPrompt) {
                overview.actionTriggered(actionId, {}, confirmPrompt, false);
            }
        }
    }

    component BatteryGauge: Item {
        id: gauge
        property var percent: null
        property bool charging: false
        property bool unavailable: false
        property bool lowState: false
        property int gaugeWidth: 20
        property int gaugeHeight: 10
        property string chargingObjectName: "charging-icon"

        readonly property bool known: !unavailable && percent !== null && percent !== undefined
        readonly property bool low: known && (lowState || Number(percent) <= 20)
        readonly property color borderInk: low ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
        readonly property color fillInk: !known
            ? Kirigami.Theme.disabledTextColor
            : low
                ? Kirigami.Theme.negativeTextColor
                : Kirigami.Theme.positiveTextColor

        implicitWidth: gaugeWidth + 3
        implicitHeight: Math.max(gaugeHeight, 16)

        Rectangle {
            id: body
            x: 0
            y: Math.round((parent.height - height) / 2)
            width: gauge.gaugeWidth
            height: gauge.gaugeHeight
            radius: Math.max(2, Math.round(gauge.gaugeHeight * 0.25))
            color: "transparent"
            border.width: 1
            border.color: gauge.borderInk
            opacity: gauge.known ? 0.9 : 0.45

            Rectangle {
                x: parent.width
                y: Math.round((parent.height - height) / 2)
                width: 2
                height: Math.max(4, Math.round(parent.height * 0.4))
                radius: 1
                color: gauge.borderInk
            }

            Rectangle {
                x: 2
                y: 2
                height: Math.max(2, parent.height - 4)
                radius: 1
                width: gauge.known && Number(gauge.percent) > 0
                    ? Math.max(1, (parent.width - 4) * Math.max(0, Math.min(100, Number(gauge.percent))) / 100)
                    : 0
                color: gauge.fillInk
            }
        }

        // Vector lightning bolt overlaid directly on the battery icon
        Shape {
            id: boltShape
            objectName: gauge.chargingObjectName
            visible: gauge.charging
            anchors.centerIn: body
            width: Math.round(gauge.gaugeHeight * 1.15)
            height: Math.round(gauge.gaugeHeight * 1.75)

            ShapePath {
                strokeWidth: 1.4
                strokeColor: Kirigami.Theme.backgroundColor
                fillColor: Kirigami.Theme.textColor
                joinStyle: ShapePath.RoundJoin
                PathSvg {
                    path: "M 10 1 L 1 12 L 6 12 L 4 21 L 13 9 L 8 9 Z"
                }
            }

            transform: Scale {
                xScale: boltShape.width / 14
                yScale: boltShape.height / 22
            }
        }
    }

    component MetricTile: Rectangle {
        id: tile
        required property var metric

        readonly property string mKind: metric ? String(metric.kind || "status") : "status"
        readonly property string mState: metric ? String(metric.state || "unavailable") : "unavailable"
        readonly property bool isBattery: mKind === "battery"
        readonly property bool isUnavailable: mState === "unavailable"
        readonly property bool isCached: mState === "cached"
        readonly property bool isLive: !isUnavailable && !isCached
        readonly property bool isCharging: isBattery && (mState === "charging" || metric.charging === true)
        readonly property bool hasPercent: metric && typeof metric.percent === "number"
        readonly property bool isLow: !isUnavailable && (mState === "low" || (isBattery && hasPercent && metric.percent <= 20))

        implicitHeight: tileRow.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.cornerRadius * 1.5
        color: Qt.alpha(Kirigami.Theme.textColor, isLive ? 0.06 : 0.03)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, isLive ? 0.12 : 0.07)
        opacity: isUnavailable ? 0.48 : (isCached ? 0.72 : 1.0)

        HoverHandler {
            id: tileHover
        }
        PC.ToolTip.visible: tileHover.hovered && Boolean(tile.metric && tile.metric.tooltip)
        PC.ToolTip.text: (tile.metric && tile.metric.tooltip) ? String(tile.metric.tooltip) : ""

        RowLayout {
            id: tileRow
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing

            PC.Label {
                objectName: "metric-short-" + String(tile.metric ? tile.metric.id : "")
                text: tile.metric ? String(tile.metric.shortLabel || "") : ""
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                opacity: 0.78
            }

            BatteryGauge {
                visible: tile.isBattery
                percent: tile.hasPercent ? tile.metric.percent : null
                charging: tile.isCharging
                unavailable: tile.isUnavailable
                lowState: tile.isLow
                gaugeWidth: 18
                gaugeHeight: 10
                chargingObjectName: "charging-state-" + String(tile.metric ? tile.metric.id : "")
            }

            PC.Label {
                objectName: "metric-value-" + String(tile.metric ? tile.metric.id : "")
                text: tile.metric ? String(tile.metric.valueText || "—") : "—"
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: tile.isLive ? Font.DemiBold : Font.Normal
                color: tile.isUnavailable
                    ? Kirigami.Theme.disabledTextColor
                    : tile.isLow
                        ? Kirigami.Theme.negativeTextColor
                        : Kirigami.Theme.textColor
            }
        }
    }
}
