pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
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
    property var pairedBoom: null
    property bool showUpdateBanner: true
    property bool suppressDriverNotice: false
    readonly property alias heading: deviceNameLabel
    property bool busy: false
    property var switcherDevices: []
    property ShellTranslations translations: null

    signal sectionRequested(string sectionId, bool fromHub)
    signal colorWheelRequested(string sectionId)
    signal lightToggleRequested(bool currentOn)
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
    readonly property var inlineLevel: isMicrophone && metrics.length === 1 && metrics[0].kind === "level" ? metrics[0] : null
    readonly property bool showMetricsRow: metrics.length > 0 && !singleInlineBattery && !inlineLevel
    readonly property var sections: ListUtil.toList(snapshot ? snapshot.sections : null)
    readonly property bool hasSections: sections.length > 0
    readonly property bool hasSectionBadge: sections.some(function (s) {
        return Boolean(s && s.badge === true && s.id !== "boom-link");
    })
    readonly property bool isMicrophone: String(descriptor ? descriptor.kind || "" : "") === "microphone"
    readonly property var lightingDevice: pairedBoom || (!isMicrophone ? snapshot : null)
    readonly property var lightingSection: ListUtil.toList(lightingDevice?.sections).find(s => s.id === "boom-link") || null
    readonly property bool boomLightOn: lightingSection?.badge === true
    readonly property string shortcutId: pairedBoom ? "boom-link" : String(snapshot?.subtitleSectionId || "")
    readonly property string subtitle: {
        if (!pairedBoom) {
            return isMicrophone && shortcutId === "boom-link" ? "" : String(snapshot?.subtitle || "");
        }
        const name = String(pairedBoom.device.displayName);
        const prefix = String(descriptor?.vendor || "").toLowerCase() + " ";
        return prefix.length > 1 && name.toLowerCase().startsWith(prefix)
            && String(descriptor.displayName).toLowerCase().startsWith(prefix) ? name.slice(prefix.length) : name;
    }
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
            if (suppressDriverNotice && n.id === "system.no_driver") {
                return false;
            }
            if (n.category === "update_available" && !showUpdateBanner) {
                return false;
            }
            return true;
        });
    }

    spacing: Kirigami.Units.mediumSpacing

    Kirigami.Separator {
        Layout.fillWidth: true
    }

    // Shared device header with artwork, name, optional inline reading and actions.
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
                textFormat: Text.PlainText
                font.weight: Font.DemiBold
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                Accessible.role: Accessible.Heading
                Accessible.name: text
                Accessible.focusable: true
                Accessible.focused: activeFocus

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -2
                    visible: deviceNameLabel.activeFocus
                    color: "transparent"
                    border.color: Kirigami.Theme.focusColor
                    border.width: 2
                    radius: Kirigami.Units.cornerRadius
                }
            }

            PC.ToolButton {
                id: subtitleShortcut
                objectName: "subtitle-shortcut"
                visible: overview.subtitle.length > 0 && overview.shortcutId.length > 0
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                // Let the frame extend into the gap so the text stays aligned with the title.
                Layout.leftMargin: -Math.min(leftPadding, Kirigami.Units.mediumSpacing)
                flat: true
                text: overview.subtitle
                Accessible.name: deviceNameLabel.text + ", " + text
                PC.ToolTip.text: overview.lightingSection && overview.shortcutId === "boom-link"
                    ? overview.lightingDevice.device.displayName + " · " + overview.lightingSection.title
                    : text
                PC.ToolTip.visible: hovered
                onClicked: overview.sectionRequested(overview.shortcutId, false)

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
                visible: overview.subtitle.length > 0 && overview.shortcutId.length === 0
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: overview.subtitle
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

        PC.Label {
            objectName: "inline-level-value"
            visible: overview.inlineLevel !== null
            text: String(overview.inlineLevel?.valueText || "—")
            font.weight: Font.DemiBold
            opacity: overview.inlineLevel?.state === "unavailable" ? 0.48 : 1
            Accessible.name: String(overview.inlineLevel?.label || "") + " " + text
            HoverHandler { id: levelHover }
            PC.ToolTip.text: String(overview.inlineLevel?.tooltip || overview.inlineLevel?.label || "")
            PC.ToolTip.visible: levelHover.hovered && Boolean(overview.inlineLevel?.tooltip || overview.inlineLevel?.label)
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

        PC.ToolButton {
            id: cardColorWheelButton
            objectName: "card-color-wheel-button"
            visible: overview.lightingSection !== null
            flat: true
            display: PC.AbstractButton.IconOnly
            text: String(overview.lightingSection?.title || "")
            Accessible.name: text
            PC.ToolTip.text: overview.tr("Pick color", "Выбрать цвет")
                + (overview.lightingDevice?.subtitle ? " · " + overview.lightingDevice.subtitle : "")
            PC.ToolTip.visible: hovered
            onClicked: overview.colorWheelRequested(overview.lightingSection.id)

            contentItem: Item {
                implicitWidth: Kirigami.Units.iconSizes.smallMedium
                implicitHeight: implicitWidth
                Image {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.smallMedium
                    height: width
                    source: Qt.resolvedUrl("color-wheel.svg")
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
            }
        }

        PC.ToolButton {
            id: cardLightToggleButton
            objectName: "card-light-toggle-button"
            visible: overview.lightingSection !== null
            flat: true
            icon.name: overview.boomLightOn ? "brightness-high" : "brightness-low"
            display: PC.AbstractButton.IconOnly
            opacity: overview.boomLightOn ? 1.0 : 0.55
            text: overview.boomLightOn
                ? overview.tr("Turn boom arm light off", "Выключить подсветку пантографа")
                : overview.tr("Turn boom arm light on", "Включить подсветку пантографа")
            Accessible.name: text
            PC.ToolTip.text: text
            PC.ToolTip.visible: hovered
            PC.ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: overview.lightToggleRequested(overview.boomLightOn)
        }

        // Settings hub gear button (hidden when device declares no sections)
        PC.ToolButton {
            id: openSettingsButton
            objectName: "open-device-settings"
            visible: overview.hasSections
            flat: true
            icon.name: "configure"
            display: PC.AbstractButton.IconOnly
            implicitWidth: Kirigami.Units.gridUnit * 2.2
            leftPadding: Kirigami.Units.smallSpacing
            rightPadding: Kirigami.Units.smallSpacing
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
