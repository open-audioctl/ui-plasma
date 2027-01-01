pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "ListUtil.js" as ListUtil
import "ReconnectState.js" as ReconnectState

PlasmoidItem {
    id: root

    readonly property ShellTranslations translations: ShellTranslations {}

    // A tray host can keep the expanded representation alive in a hidden window.
    readonly property DevicePopup popupItem: root.fullRepresentationItem as DevicePopup
    readonly property bool popupOpen: expanded && Boolean(popupItem && popupItem.shown)

    function configValue(key, fallback) {
        return Plasmoid.configuration[key] ?? fallback;
    }

    function setConfigValue(key, value) {
        Plasmoid.configuration[key] = value;
    }

    // Plasmoid.configuration bindings with safe defaults.
    readonly property int cfgPopupWidth: configValue("popupWidth", 392)
    readonly property bool cfgShowOutputDevices: configValue("showOutputDevices", true)
    readonly property bool cfgShowMicrophone: configValue("showMicrophone", true)
    readonly property bool cfgShowHeadsetArtwork: configValue("showHeadsetArtwork", true)
    readonly property bool cfgShowInlineNoiseSettings: configValue("showInlineNoiseSettings", true)
    readonly property bool cfgShowFirmwareBanner: configValue("showFirmwareBanner", true)
    readonly property int cfgMiddleClickAction: configValue("middleClickAction", 0)
    readonly property bool cfgWheelChangesMicWithShift: configValue("wheelChangesMicWithShift", true)
    readonly property bool cfgVolumeFeedback: configValue("volumeFeedback", true)
    readonly property bool cfgConfirmDisruptiveChanges: configValue("confirmDisruptiveChanges", true)
    readonly property bool cfgAutoSwitchToActiveOutput: configValue("autoSwitchToActiveOutput", true)
    readonly property int cfgBatteryPollIntervalSec: configValue("batteryPollIntervalSec", 12)
    readonly property bool cfgShowHeadsetInTooltip: configValue("showHeadsetInTooltip", true)
    readonly property bool cfgCheckFirmwareOnConnect: configValue("checkFirmwareOnConnect", true)
    readonly property string cfgNetworkProxy: String(configValue("networkProxy", "")).trim()
    property bool proxySyncReady: false
    property bool proxyChangePending: false

    function syncProxyOnRegistration() {
        if (proxySyncReady && client.serviceRegistered && (cfgNetworkProxy.length > 0 || proxyChangePending)) {
            client.setNetworkProxy(cfgNetworkProxy);
            proxyChangePending = false;
        }
    }

    onCfgNetworkProxyChanged: {
        if (proxySyncReady) {
            proxyChangePending = true;
            syncProxyOnRegistration();
        }
    }

    Component.onCompleted: {
        proxySyncReady = true;
        syncProxyOnRegistration();
    }

    function tr(enText, ruText) {
        return translations.tr(enText, ruText);
    }

    readonly property Sound soundModel: sound
    readonly property alias recommendationSource: recommendations
    readonly property int suggestionReset: configValue("driverSuggestionReset", 0)
    onSuggestionResetChanged: recommendations.support.restore("")

    Binding {
        target: recommendations.support
        property: "hiddenIds"
        value: ListUtil.toList(root.configValue("hiddenDriverModels", []))
    }

    InstallController {
        id: installation
        source: recommendations
        active: recommendations.active
        preferredHelper: root.configValue("driverHelper", "paru")
        overviews: client.overviews
        onRefreshRequested: client.refreshDevices(true)
    }

    Sound {
        id: sound
        feedbackEnabled: root.cfgVolumeFeedback
    }

    DeviceClient {
        id: client
        active: root.popupOpen
        autoRefreshOnConnect: root.cfgCheckFirmwareOnConnect
        onServiceRegisteredChanged: root.syncProxyOnRegistration()
        onMetricsReply: function (token, metrics) {
            batteryPoll.finish(token, metrics);
        }
        onMetricsSkipped: function (token) {
            batteryPoll.skip(token);
        }
    }

    RecommendationSource {
        id: recommendations
        active: root.popupOpen && root.configValue("driverSuggestions", true)
        sound: root.soundModel
        bus: client.audioBus
    }

    readonly property var primarySnapshot: {
        const list = ListUtil.toList(client.overviews);
        if (list.length === 0) {
            return null;
        }
        const outName = (sound.output && sound.output.name) ? String(sound.output.name) : "";
        if (cfgAutoSwitchToActiveOutput && outName.length > 0) {
            const matched = ListUtil.matchSnapshotByNode(list, "outputNames", outName, "");
            if (matched) {
                return matched;
            }
        }
        return (popupItem ? popupItem.primaryOutputSnapshot : null) || list[0];
    }

    // Tray icon MUST always remain the standard speaker icon.
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    Plasmoid.icon: sound.icon

    toolTipMainText: sound.output
        ? (sound.output.description + " · " + (sound.output.muted ? tr("Muted", "Без звука") : sound.percent(sound.output) + "%"))
        : tr("No output device", "Нет устройства вывода")

    toolTipSubText: {
        const lines = [];
        if (sound.input) {
            lines.push(
                tr("Microphone", "Микрофон") + " · "
                    + (sound.input.muted ? tr("Muted", "Выключен") : sound.percent(sound.input) + "%")
            );
        }
        if (primarySnapshot && cfgShowHeadsetInTooltip) {
            const devName = primarySnapshot.device ? String(primarySnapshot.device.displayName || "") : "";
            const outDesc = sound.output ? String(sound.output.description || "") : "";
            const dup = devName.length > 0 && outDesc.toLowerCase().indexOf(devName.toLowerCase()) !== -1;
            if (devName.length > 0 && !dup) {
                lines.push(devName);
            }
            const metricsList = ListUtil.toList(primarySnapshot.metrics);
            const metricParts = [];
            for (let i = 0; i < metricsList.length; ++i) {
                const m = metricsList[i];
                if (!m || m.state === "unavailable") {
                    continue;
                }
                const labelPart = metricsList.length > 1 ? (String(m.shortLabel || "") + " ") : "";
                const suffix = (m.state === "charging" || m.charging === true)
                    ? (" (" + tr("charging", "зарядка") + ")")
                    : (m.state === "cached" ? (" (" + tr("cached", "кеш") + ")") : "");
                metricParts.push(labelPart + String(m.valueText || "") + suffix);
            }
            if (metricParts.length > 0) {
                lines.push(metricParts.join(" · "));
            }
            if (primarySnapshot.subtitle) {
                lines.push(String(primarySnapshot.subtitle));
            }
            const notices = ListUtil.toList(primarySnapshot.notices);
            for (let i = 0; i < notices.length; ++i) {
                if (notices[i] && notices[i].category === "update_available" && notices[i].text) {
                    lines.push(String(notices[i].text));
                }
            }
        }
        return lines.join("\n");
    }

    toolTipItem: TrayTooltip {
        sound: root.soundModel
        snapshot: root.primarySnapshot
        showDevice: root.cfgShowHeadsetInTooltip
        wheelChangesMicWithShift: root.cfgWheelChangesMicWithShift
        middleClickAction: root.cfgMiddleClickAction
        translations: root.translations
    }

    // Pure helper so middle-click cycling of primaryChoiceId is deterministic and testable.
    function nextPrimaryChoiceWrite(snapshot) {
        if (!snapshot || !snapshot.device || !snapshot.device.id || !snapshot.primaryChoiceId) {
            return null;
        }
        const choiceId = String(snapshot.primaryChoiceId);
        const controls = ListUtil.toList(snapshot.quickControls);
        const ctrl = controls.find(function (c) {
            return c && String(c.id) === choiceId;
        });
        const opts = ctrl ? ListUtil.toList(ctrl.options) : [];
        if (!ctrl || ctrl.kind !== "choice" || ctrl.writable !== true || opts.length < 2) {
            return null;
        }
        // Only cycle across options that do not require an interactive confirmation prompt.
        const safeOptions = opts.filter(function (o) {
            return o && !o.confirm;
        });
        if (safeOptions.length < 2 || ctrl.confirm) {
            return null;
        }
        const current = String(ctrl.value ?? "");
        let idx = -1;
        for (let i = 0; i < safeOptions.length; ++i) {
            if (String(safeOptions[i].value) === current) {
                idx = i;
                break;
            }
        }
        const nextOpt = safeOptions[(idx + 1) % safeOptions.length];
        return {
            deviceId: String(snapshot.device.id),
            controlId: choiceId,
            value: String(nextOpt.value),
            expectsReconnect: Boolean(ctrl.expectsReconnect)
        };
    }

    function handleMiddleClick() {
        if (cfgMiddleClickAction === 1) {
            const write = nextPrimaryChoiceWrite(primarySnapshot);
            if (write) {
                client.setControl(write.deviceId, write.controlId, write.value, false, write.expectsReconnect);
            }
            return;
        }
        if (cfgMiddleClickAction === 2 && sound.input) {
            sound.input.muted = !sound.input.muted;
            return;
        }
        if (sound.output) {
            sound.output.muted = !sound.output.muted;
        }
    }

    compactRepresentation: MouseArea {
        implicitWidth: Kirigami.Units.iconSizes.medium
        implicitHeight: Kirigami.Units.iconSizes.medium
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: function (mouse) {
            if (mouse.button === Qt.LeftButton) {
                root.expanded = !root.expanded;
            } else {
                root.handleMiddleClick();
            }
        }
        onWheel: function (wheel) {
            const adjustMic = root.cfgWheelChangesMicWithShift && Boolean(wheel.modifiers & Qt.ShiftModifier);
            sound.wheel(wheel.angleDelta.y || wheel.angleDelta.x, adjustMic);
            wheel.accepted = true;
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height)
            height: width
            source: Plasmoid.icon
        }
    }

    fullRepresentation: DevicePopup {
        id: popup
        mixer: sound
        installer: installation
        onHideModel: function (modelId) {
            const previous = recommendations.support.hiddenIds;
            if (!previous.includes(modelId)) {
                root.setConfigValue("hiddenDriverModels", previous.concat([modelId]));
            }
        }
        onHelperChosen: function (helper) {
            root.setConfigValue("driverHelper", helper);
        }
        overviews: client.overviews
        assetUrls: client.assets.cache
        sectionSnapshot: client.activeSectionSnapshot
        busy: ReconnectState.isPopupBusy(client.busy, client.reconnectingDeviceId, client.reconnectingSawDrop)
        loading: client.loading || client.reconnectTimerRunning
        errorText: ReconnectState.shouldSuppressErrorBanner(
            client.reconnectTimerRunning,
            client.reconnectingDeviceId,
            client.reconnectingSawDrop
        ) ? "" : (client.errorText || batteryPoll.errorText)

        popupWidth: root.cfgPopupWidth
        showOutputDevices: root.cfgShowOutputDevices
        showMicrophone: root.cfgShowMicrophone
        showHeadsetArtwork: root.cfgShowHeadsetArtwork
        showInlineNoiseSettings: root.cfgShowInlineNoiseSettings
        showFirmwareBanner: root.cfgShowFirmwareBanner
        confirmDisruptiveChanges: root.cfgConfirmDisruptiveChanges
        autoSwitchToActiveOutput: root.cfgAutoSwitchToActiveOutput

        onDeviceSelected: function (deviceId) {
            client.bumpGeneration();
            client.fetchOverview(deviceId);
        }
        onRefreshRequested: {
            client.refreshDevices(true);
            recommendations.refresh();
        }
        onSectionRequested: function (deviceId, sectionId) {
            client.fetchSection(deviceId, sectionId);
        }
        onControlChangeRequested: function (deviceId, controlId, value, confirmed, expectsReconnect) {
            client.setControl(deviceId, controlId, value, confirmed, expectsReconnect);
        }
        onActionInvokeRequested: function (deviceId, actionId, args, confirmed, expectsReconnect) {
            client.invokeAction(deviceId, actionId, args, confirmed, expectsReconnect, false);
        }

        Connections {
            target: root
            function onPopupOpenChanged() {
                if (!root.popupOpen) {
                    popup.reset();
                }
            }
        }
    }

    BatteryPoll {
        id: batteryPoll
        interval: Math.max(5, root.cfgBatteryPollIntervalSec) * 1000
        generation: client.requestGeneration
        active: root.popupOpen && client.serviceRegistered && deviceIds.length > 0
        deviceIds: root.popupItem ? root.popupItem.openDeviceIds : []
        operationActiveIds: client.operationActiveIds
        blocked: client.busy || client.loading
        onRequested: function (token) {
            client.readMetrics(token.deviceId, token);
        }
        onCloseSessionRequested: function (deviceId) {
            client.closeSession(deviceId);
        }
    }

    Connections {
        target: root
        function onPopupOpenChanged() {
            if (!root.popupOpen) {
                batteryPoll.closeAllSessions();
            }
        }
    }
}
