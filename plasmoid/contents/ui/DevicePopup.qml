pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.extras as PlasmaExtras
import "ListUtil.js" as ListUtil

PlasmaExtras.Representation {
    id: page

    readonly property ShellTranslations translations: ShellTranslations {}
    readonly property bool shown: visible && Boolean(Window.window && Window.window.visible)
    required property Sound mixer
    property InstallController installer: null

    // Array of DeviceSnapshot objects from open-audioctld (empty when daemon absent)
    property var overviews: []
    // Map of assetId -> data URL loaded via Manager1.GetAsset
    property var assetUrls: ({})
    // Current SectionSnapshot for (activeDeviceId, activeSection.id)
    property var sectionSnapshot: null
    property bool busy: false
    property bool loading: false
    property string errorText: ""

    // Configuration properties (wired from Plasmoid.configuration in main.qml)
    property int popupWidth: 392
    property bool showMicrophone: true
    property bool showHeadsetArtwork: true
    property bool showInlineNoiseSettings: true
    property bool showFirmwareBanner: true
    property bool confirmDisruptiveChanges: true
    property bool autoSwitchToActiveOutput: true

    // Manual selection preserved when autoSwitchToActiveOutput === false or user picks via switcher
    property string selectedOutputDeviceId: ""
    property string selectedInputDeviceId: ""
    property string activeDeviceId: ""
    property int tab: 0
    property bool settingsHubOpen: false
    property var section: null
    property bool sectionOpenedFromHub: false
    property var pendingConfirm: null

    signal hideModel(string modelId)
    signal helperChosen(string helper)
    signal deviceSelected(string deviceId)
    signal refreshRequested()
    signal sectionRequested(string deviceId, string sectionId)
    signal controlChangeRequested(string deviceId, string controlId, var value, bool confirmed, bool expectsReconnect)
    signal actionInvokeRequested(string deviceId, string actionId, var args, bool confirmed, bool expectsReconnect)

    function tr(enText, ruText) {
        return translations.tr(enText, ruText);
    }

    function tr1(enTemplate, ruTemplate, arg1) {
        return translations.tr1(enTemplate, ruTemplate, arg1);
    }

    function scrollToTop() {
        const flickable = scroll.contentItem as Flickable;
        if (flickable) {
            flickable.contentY = 0;
        }
    }

    // DriverOffers requests a handover only when the disappearing offer held focus.
    function focusReplacement(modelId) {
        if (!shown || !soundPage || !installer || pendingConfirm) {
            return;
        }
        const record = installer.source.support.records.find(r => r.modelId === modelId);
        const matches = snap => ListUtil.isHardwareDriver(snap) && snap.connected !== false
            && snap.device.driverId + "/" + snap.device.model === modelId
            && (snap.sections?.length || snap.quickControls?.length || snap.metrics?.length);
        // deviceKey is the roster index. Partial overview replies may not yet be in sync.
        const keyed = overviews[record?.deviceKey];
        const target = matches(keyed) ? keyed : ListUtil.toList(overviews).find(matches);
        if (!target) {
            return;
        }
        const id = target.device.id;
        const cardId = id === pairedBoomSnapshot?.device.id ? pairedMicrophone.device.id : id;
        const card = outputDeviceCard.deviceId === cardId ? outputDeviceCard
            : inputDeviceCard.deviceId === cardId ? inputDeviceCard
            : extraCards.itemAt(unpairedHardware.findIndex(s => s.device.id === cardId)) as DeviceOverview;
        if (!card || !card.visible) {
            return;
        }
        card.heading.forceActiveFocus(Qt.TabFocusReason);
        bodyCol.ensurePolished();
        const flickable = scroll.contentItem as Flickable;
        if (flickable) {
            const y = card.mapToItem(flickable.contentItem, 0, 0).y;
            flickable.contentY = Math.max(0, Math.min(y, flickable.contentHeight - flickable.height));
        }
    }

    function findOverviewById(deviceId) {
        const list = ListUtil.toList(overviews);
        const target = String(deviceId || "");
        if (target.length === 0) {
            return null;
        }
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].device && String(list[i].device.id) === target) {
                return list[i];
            }
        }
        return null;
    }

    function snapshotHasNode(snap, fieldName, nodeName) {
        if (!snap || !nodeName) {
            return false;
        }
        return ListUtil.toList(snap[fieldName]).indexOf(String(nodeName)) >= 0;
    }

    function assetForSnapshot(snap) {
        if (!showHeadsetArtwork || !snap || !snap.device || !snap.device.visual || !snap.device.visual.assetId) {
            return "";
        }
        const aid = String(snap.device.visual.assetId);
        return (assetUrls && assetUrls[aid]) ? String(assetUrls[aid]) : "";
    }

    function artworkForPulseNode(pulseObj) {
        if (!showHeadsetArtwork || !pulseObj || !pulseObj.name) {
            return "";
        }
        const nodeName = String(pulseObj.name);
        const list = ListUtil.toList(overviews);
        let fallbackAsset = "";
        for (let i = 0; i < list.length; ++i) {
            const snap = list[i];
            if (snapshotHasNode(snap, "outputNames", nodeName) || snapshotHasNode(snap, "inputNames", nodeName)) {
                const art = assetForSnapshot(snap);
                if (art.length > 0) {
                    if (ListUtil.isHardwareDriver(snap)) {
                        return art;
                    }
                    if (fallbackAsset.length === 0) {
                        fallbackAsset = art;
                    }
                }
            }
        }
        return fallbackAsset;
    }

    readonly property var primaryOutputSnapshot: {
        const list = ListUtil.toList(overviews);
        if (list.length === 0) {
            return null;
        }
        const activeOutName = (mixer && mixer.output && mixer.output.name) ? String(mixer.output.name) : "";
        if (autoSwitchToActiveOutput && activeOutName.length > 0) {
            const matched = ListUtil.matchSnapshotByNode(list, "outputNames", activeOutName, "");
            if (matched) {
                return matched;
            }
        }
        if (selectedOutputDeviceId.length > 0) {
            const manual = findOverviewById(selectedOutputDeviceId);
            if (manual) {
                return manual;
            }
        }
        let systemFallback = null;
        for (let i = 0; i < list.length; ++i) {
            const s = list[i];
            if (s && s.device && ListUtil.toList(s.outputNames).length > 0) {
                if (ListUtil.isHardwareDriver(s)) {
                    return s;
                }
                if (!systemFallback) {
                    systemFallback = s;
                }
            }
        }
        return systemFallback || list.find(s => s?.device?.kind === "microphone") || list[0];
    }

    readonly property var inputSwitcherDevices: {
        const list = ListUtil.toList(overviews);
        const primaryId = (primaryOutputSnapshot && primaryOutputSnapshot.device)
            ? String(primaryOutputSnapshot.device.id)
            : "";
        return list.filter(function (s) {
            if (!s || !s.device || String(s.device.id) === primaryId) {
                return false;
            }
            return String(s.device.kind) === "microphone"
                || ListUtil.toList(s.inputNames).length > 0;
        });
    }

    readonly property var independentInputSnapshot: {
        const list = ListUtil.toList(overviews);
        if (list.length === 0) {
            return null;
        }
        const primaryId = (primaryOutputSnapshot && primaryOutputSnapshot.device)
            ? String(primaryOutputSnapshot.device.id)
            : "";
        if (selectedInputDeviceId.length > 0 && selectedInputDeviceId !== primaryId) {
            const manual = findOverviewById(selectedInputDeviceId);
            if (manual && manual.device
                    && (String(manual.device.kind) === "microphone" || ListUtil.toList(manual.inputNames).length > 0)) {
                return manual;
            }
        }
        const activeInName = (mixer && mixer.input && mixer.input.name) ? String(mixer.input.name) : "";
        if (activeInName.length > 0) {
            const matched = ListUtil.matchSnapshotByNode(list, "inputNames", activeInName, primaryId);
            if (matched) {
                return matched;
            }
        }
        let systemFallback = null;
        for (let i = 0; i < list.length; ++i) {
            const s = list[i];
            if (s && s.device && String(s.device.id) !== primaryId && String(s.device.kind) === "microphone") {
                if (ListUtil.isHardwareDriver(s)) {
                    return s;
                }
                if (!systemFallback) {
                    systemFallback = s;
                }
            }
        }
        return systemFallback;
    }

    readonly property var activeDeviceSnapshot: findOverviewById(activeDeviceId) || primaryOutputSnapshot
    readonly property var activeDeviceSections: ListUtil.toList(activeDeviceSnapshot ? activeDeviceSnapshot.sections : null)
    readonly property bool soundPage: tab === 0 && !section && !settingsHubOpen
    readonly property bool hasAnyDevice: primaryOutputSnapshot !== null || independentInputSnapshot !== null || offers.hasOffers
    // A package can unlock several devices, including ones without a Pulse node.
    readonly property var additionalHardware: ListUtil.toList(overviews).filter(s => ListUtil.isHardwareDriver(s)
        && s.device.id !== primaryOutputSnapshot?.device.id && s.device.id !== independentInputSnapshot?.device.id)
    // Prefer a microphone with its own lighting settings. Other microphones use the arm's section.
    readonly property var pairedMicrophone: {
        const mic = independentInputSnapshot;
        const linked = s => s?.device?.kind === "microphone" && s.sections?.some(section => section.id === "boom-link");
        if (linked(mic)) {
            return mic;
        }
        return ListUtil.toList(overviews).find(linked)
            || (mic?.device?.kind === "microphone" ? mic : null)
            || (primaryOutputSnapshot?.device?.kind === "microphone" ? primaryOutputSnapshot : null);
    }
    readonly property var pairedBoomSnapshot: pairedMicrophone ? additionalHardware.find(s =>
        s.device.kind === "audio_interface" && s.connected !== false && s.sections?.some(section => section.id === "boom-link")) || null : null
    readonly property var unpairedHardware: additionalHardware.filter(s => s !== pairedBoomSnapshot)
    readonly property string headerTitle: section
        ? String(section.title || "")
        : (activeDeviceSnapshot && activeDeviceSnapshot.device
            ? String(activeDeviceSnapshot.device.displayName || tr("Device Settings", "Настройки устройства"))
            : tr("Device Settings", "Настройки устройства"))

    readonly property var openDeviceIds: {
        const ids = [];
        if (primaryOutputSnapshot && primaryOutputSnapshot.device && primaryOutputSnapshot.device.id) {
            ids.push(String(primaryOutputSnapshot.device.id));
        }
        if (independentInputSnapshot && independentInputSnapshot.device && independentInputSnapshot.device.id) {
            const inId = String(independentInputSnapshot.device.id);
            if (ids.indexOf(inId) < 0) {
                ids.push(inId);
            }
        }
        for (const snapshot of additionalHardware) {
            ids.push(String(snapshot.device.id));
        }
        if (activeDeviceId.length > 0 && ids.indexOf(activeDeviceId) < 0 && findOverviewById(activeDeviceId)) {
            ids.push(activeDeviceId);
        }
        return ids;
    }

    property string activeColorTargetDeviceId: ""
    property string activeColorTargetSectionId: ""

    implicitWidth: Math.max(340, Math.min(540, popupWidth))
    implicitHeight: 452
    Layout.minimumWidth: Kirigami.Units.gridUnit * 18
    Layout.minimumHeight: Kirigami.Units.gridUnit * 15

    function selectManualDevice(deviceId) {
        selectedOutputDeviceId = String(deviceId || "");
        pendingConfirm = null;
        if (section || settingsHubOpen) {
            settingsHubOpen = false;
            sectionOpenedFromHub = false;
            section = null;
        }
        deviceSelected(selectedOutputDeviceId);
    }

    function selectManualInputDevice(deviceId) {
        selectedInputDeviceId = String(deviceId || "");
        pendingConfirm = null;
        if (section || settingsHubOpen) {
            settingsHubOpen = false;
            sectionOpenedFromHub = false;
            section = null;
        }
        deviceSelected(selectedInputDeviceId);
    }

    function openSettingsHubFor(deviceId) {
        const snap = findOverviewById(deviceId);
        if (!snap || ListUtil.toList(snap.sections).length === 0) {
            return;
        }
        pendingConfirm = null;
        activeDeviceId = String(deviceId);
        section = null;
        sectionOpenedFromHub = false;
        settingsHubOpen = true;
        sectionRequested(activeDeviceId, "");
        scrollToTop();
        popupHeader.focusBack();
    }

    function openSectionFor(deviceId, sectionId, fromHub) {
        const snap = findOverviewById(deviceId);
        const secs = snap ? ListUtil.toList(snap.sections) : [];
        if (secs.length === 0) {
            return;
        }
        const desc = secs.find(function (s) {
            return s && String(s.id) === String(sectionId);
        }) || null;
        if (!desc) {
            return;
        }
        pendingConfirm = null;
        activeDeviceId = String(deviceId);
        section = desc;
        sectionOpenedFromHub = Boolean(fromHub);
        settingsHubOpen = false;
        sectionRequested(activeDeviceId, String(desc.id));
        scrollToTop();
        popupHeader.focusBack();
    }

    function navigateBack() {
        pendingConfirm = null;
        if (section) {
            const returnToHub = sectionOpenedFromHub;
            const devId = activeDeviceId;
            section = null;
            sectionOpenedFromHub = false;
            sectionRequested(devId, "");
            settingsHubOpen = returnToHub;
            scrollToTop();
            if (returnToHub) {
                popupHeader.focusBack();
            }
        } else if (settingsHubOpen) {
            settingsHubOpen = false;
            scrollToTop();
        }
    }

    function reset() {
        cardColorPicker.close();
        tab = 0;
        pendingConfirm = null;
        settingsHubOpen = false;
        sectionOpenedFromHub = false;
        if (section) {
            const devId = activeDeviceId;
            section = null;
            sectionRequested(devId, "");
        }
    }

    function requestControlWrite(deviceId, controlId, value, confirmPrompt, expectsReconnect) {
        if (confirmPrompt) {
            pendingConfirm = {
                kind: "control",
                deviceId: String(deviceId),
                controlId: String(controlId),
                value: value,
                expectsReconnect: Boolean(expectsReconnect),
                severity: String(confirmPrompt.severity || "warning"),
                text: String(confirmPrompt.text || ""),
                confirmLabel: String(confirmPrompt.confirmLabel || tr("Confirm", "Подтвердить")),
                cancelLabel: String(confirmPrompt.cancelLabel || tr("Cancel", "Отмена"))
            };
            scrollToTop();
            return;
        }
        if (expectsReconnect && confirmDisruptiveChanges) {
            pendingConfirm = {
                kind: "control",
                deviceId: String(deviceId),
                controlId: String(controlId),
                value: value,
                expectsReconnect: true,
                severity: "warning",
                text: tr(
                    "Changing this setting may temporarily disconnect the device. Continue?",
                    "Изменение этого параметра может временно прервать соединение с устройством. Продолжить?"
                ),
                confirmLabel: tr("Continue", "Продолжить"),
                cancelLabel: tr("Cancel", "Отмена")
            };
            scrollToTop();
            return;
        }
        controlChangeRequested(String(deviceId), String(controlId), value, false, Boolean(expectsReconnect));
    }

    function requestActionInvoke(deviceId, actionId, args, confirmPrompt, expectsReconnect) {
        if (confirmPrompt) {
            pendingConfirm = {
                kind: "action",
                deviceId: String(deviceId),
                actionId: String(actionId),
                args: args || ({}),
                expectsReconnect: Boolean(expectsReconnect),
                severity: String(confirmPrompt.severity || "warning"),
                text: String(confirmPrompt.text || ""),
                confirmLabel: String(confirmPrompt.confirmLabel || tr("Confirm", "Подтвердить")),
                cancelLabel: String(confirmPrompt.cancelLabel || tr("Cancel", "Отмена"))
            };
            scrollToTop();
            return;
        }
        if (expectsReconnect && confirmDisruptiveChanges) {
            pendingConfirm = {
                kind: "action",
                deviceId: String(deviceId),
                actionId: String(actionId),
                args: args || ({}),
                expectsReconnect: true,
                severity: "warning",
                text: tr(
                    "Running this action may temporarily disconnect the device. Continue?",
                    "Выполнение этого действия может временно прервать соединение с устройством. Продолжить?"
                ),
                confirmLabel: tr("Continue", "Продолжить"),
                cancelLabel: tr("Cancel", "Отмена")
            };
            scrollToTop();
            return;
        }
        actionInvokeRequested(String(deviceId), String(actionId), args || ({}), false, Boolean(expectsReconnect));
    }

    function confirmPending() {
        const p = pendingConfirm;
        if (!p) {
            return;
        }
        pendingConfirm = null;
        if (p.kind === "control") {
            controlChangeRequested(p.deviceId, p.controlId, p.value, true, p.expectsReconnect);
        } else if (p.kind === "action") {
            actionInvokeRequested(p.deviceId, p.actionId, p.args, true, p.expectsReconnect);
        }
    }

    function severityToType(sev) {
        switch (String(sev || "warning")) {
        case "info":
            return Kirigami.MessageType.Information;
        case "positive":
            return Kirigami.MessageType.Positive;
        case "error":
            return Kirigami.MessageType.Error;
        default:
            return Kirigami.MessageType.Warning;
        }
    }

    onOverviewsChanged: {
        // Keep active section descriptor synchronized with latest snapshot
        if (section && activeDeviceId.length > 0) {
            const snap = findOverviewById(activeDeviceId);
            const secs = snap ? ListUtil.toList(snap.sections) : [];
            if (secs.length > 0) {
                const updated = secs.find(function (s) {
                    return s && String(s.id) === String(section.id);
                });
                if (updated) {
                    section = updated;
                }
            }
        }
    }

    Keys.onEscapePressed: function (event) {
        if (pendingConfirm) {
            pendingConfirm = null;
        } else if (section || settingsHubOpen) {
            navigateBack();
        } else if (tab !== 0) {
            reset();
        } else {
            event.accepted = false;
        }
    }

    header: PopupHeader {
        id: popupHeader
        tab: page.tab
        popupWidth: page.popupWidth
        inSection: Boolean(page.section) || page.settingsHubOpen
        busy: page.busy
        loading: page.loading
        hasAnyDevice: page.hasAnyDevice
        title: page.headerTitle
        translations: page.translations
        onTabSelected: function (index) {
            page.tab = index;
            page.scrollToTop();
        }
        onBackRequested: page.navigateBack()
        onRefreshRequested: page.refreshRequested()
    }

    contentItem: PC.ScrollView {
        id: scroll
        clip: true
        contentWidth: availableWidth
        PC.ScrollBar.horizontal.policy: PC.ScrollBar.AlwaysOff

        Item {
            width: scroll.availableWidth
            implicitHeight: bodyCol.implicitHeight + Kirigami.Units.largeSpacing * 2

            ColumnLayout {
                id: bodyCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.mediumSpacing

                // ── Confirmation Banner (mandatory contract confirm OR optional reconnect warning) ──
                Kirigami.InlineMessage {
                    id: confirmBanner
                    objectName: "confirm-banner"
                    Layout.fillWidth: true
                    visible: page.pendingConfirm !== null
                    type: page.pendingConfirm ? page.severityToType(page.pendingConfirm.severity) : Kirigami.MessageType.Warning
                    text: page.pendingConfirm ? page.pendingConfirm.text : ""
                    actions: [
                        Kirigami.Action {
                            objectName: "confirm-cancel-action"
                            text: page.pendingConfirm ? page.pendingConfirm.cancelLabel : page.tr("Cancel", "Отмена")
                            onTriggered: page.pendingConfirm = null
                        },
                        Kirigami.Action {
                            objectName: "confirm-accept-action"
                            text: page.pendingConfirm ? page.pendingConfirm.confirmLabel : page.tr("Confirm", "Подтвердить")
                            onTriggered: page.confirmPending()
                        }
                    ]
                }

                // ── Error Banner ──
                Kirigami.InlineMessage {
                    objectName: "error-banner"
                    Layout.fillWidth: true
                    visible: page.errorText.length > 0 && page.tab !== 1 && (page.settingsHubOpen || Boolean(page.section) || page.hasAnyDevice)
                    type: Kirigami.MessageType.Error
                    text: page.errorText
                    actions: [
                        Kirigami.Action {
                            objectName: "error-retry-action"
                            text: page.tr("Retry", "Повторить")
                            enabled: !page.loading
                            onTriggered: page.refreshRequested()
                        }
                    ]
                }

                // ── Section 1: System Audio Output, Compact Microphone ──
                PopupSoundControls {
                    objectName: "sound-card"
                    Layout.fillWidth: true
                    visible: page.soundPage
                    mixer: page.mixer
                    showHeadsetArtwork: page.showHeadsetArtwork
                    showMicrophone: page.showMicrophone
                    artworkResolver: page.artworkForPulseNode
                    translations: page.translations
                }

                DriverOffers {
                    id: offers
                    Layout.fillWidth: true
                    visible: page.soundPage && hasOffers
                    installer: page.installer
                    onHideModel: modelId => page.hideModel(modelId)
                    onHelperChosen: helper => page.helperChosen(helper)
                    onFocusModel: modelId => Qt.callLater(page.focusReplacement, modelId)
                }

                PopupDeviceCard {
                    id: outputDeviceCard
                    objectName: "output-device-card"
                    visible: page.soundPage && page.primaryOutputSnapshot !== null
                    snapshot: page.primaryOutputSnapshot
                    switcherDevices: ListUtil.toList(page.overviews).filter(s => ListUtil.toList(s?.outputNames).length > 0)
                    onDeviceSwitchRequested: function (deviceId) {
                        page.selectManualDevice(deviceId);
                    }
                }

                PopupDeviceCard {
                    id: inputDeviceCard
                    objectName: "input-device-card"
                    visible: page.soundPage && page.independentInputSnapshot !== null
                    snapshot: page.independentInputSnapshot
                    switcherDevices: page.inputSwitcherDevices
                    onDeviceSwitchRequested: function (deviceId) {
                        page.selectManualInputDevice(deviceId);
                    }
                }
                Repeater {
                    id: extraCards
                    model: page.unpairedHardware.length
                    delegate: PopupDeviceCard {
                        required property int index
                        objectName: "device-card-" + (snapshot ? String(snapshot.device.id) : index)
                        visible: page.soundPage && snapshot !== null
                        snapshot: page.unpairedHardware[index] ?? null
                    }
                }

                MixerStreams {
                    Layout.fillWidth: true
                    visible: !page.section && !page.settingsHubOpen
                        && (page.tab === 1 || !page.hasAnyDevice || hasStreams)
                    showDevices: page.tab === 1
                    showArtwork: page.showHeadsetArtwork
                    artworkResolver: page.artworkForPulseNode
                    sound: page.mixer
                    translations: page.translations
                }

                // ── Device Settings Hub (sections in emitted order) ──
                ColumnLayout {
                    objectName: "settings-hub-card"
                    Layout.fillWidth: true
                    visible: page.settingsHubOpen && !page.section && page.activeDeviceSnapshot !== null
                    spacing: 1

                    Repeater {
                        model: page.activeDeviceSections

                        delegate: NativeListRow {
                            id: sectionItem
                            required property var modelData
                            required property int index
                            objectName: "open-section-" + String(modelData.id || "")
                            Layout.fillWidth: true
                            topPadding: 4
                            bottomPadding: 4
                            onClicked: page.openSectionFor(page.activeDeviceId, modelData.id, true)

                            contentItem: RowLayout {
                                spacing: Kirigami.Units.mediumSpacing

                                Kirigami.Icon {
                                    source: sectionItem.modelData.icon ? String(sectionItem.modelData.icon) : "configure"
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                                    Layout.preferredHeight: Layout.preferredWidth
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 1

                                    PC.Label {
                                        Layout.fillWidth: true
                                        text: String(sectionItem.modelData.title || "")
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    PC.Label {
                                        Layout.fillWidth: true
                                        visible: Boolean(sectionItem.modelData.subtitle)
                                        text: String(sectionItem.modelData.subtitle || "")
                                        font: Kirigami.Theme.smallFont
                                        wrapMode: Text.WordWrap
                                        opacity: 0.72
                                    }
                                }

                                Rectangle {
                                    objectName: "badge-" + String(sectionItem.modelData.id || "")
                                    visible: Boolean(sectionItem.modelData.badge === true)
                                    Layout.preferredWidth: 8
                                    Layout.preferredHeight: 8
                                    radius: 4
                                    color: Kirigami.Theme.positiveTextColor
                                }

                                Kirigami.Icon {
                                    source: "go-next"
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                    Layout.preferredHeight: Layout.preferredWidth
                                    opacity: 0.65
                                }
                            }
                        }
                    }
                }

                // ── Section Detail View ──
                SectionView {
                    id: sectionView
                    objectName: "section-view"
                    Layout.fillWidth: true
                    visible: page.section !== null
                    sectionDescriptor: page.section
                    sectionSnapshot: page.sectionSnapshot
                    busy: page.busy || page.pendingConfirm !== null
                    errorText: page.errorText
                    translations: page.translations
                    onSectionRequested: function (sectionId) {
                        page.openSectionFor(page.activeDeviceId, sectionId, page.sectionOpenedFromHub);
                    }
                    onEditColor: function (slot) {
                        page.activeColorTargetDeviceId = page.activeDeviceId;
                        page.activeColorTargetSectionId = page.section.id;
                        cardColorPicker.openFor(page.activeDeviceId, page.section.id, slot);
                    }
                    onControlChangeRequested: function (controlId, value, confirmPrompt, expectsReconnect) {
                        const snapshot = page.sectionSnapshot;
                        page.requestControlWrite(page.activeDeviceId, controlId, value, confirmPrompt, expectsReconnect);
                        if (snapshot?.sectionId === "boom-link" && /^(mic|unmuted|muted)_preset$/.test(controlId)
                                && !confirmPrompt && !expectsReconnect) {
                            for (const group of snapshot.groups) {
                                for (const c of group.controls) {
                                    if (!c.writable || c.confirm || c.expectsReconnect) continue;
                                    if (c.id === "effect" && c.value === "flow") {
                                        page.requestControlWrite(snapshot.deviceId, "effect", "static", null, false);
                                    } else if (c.id === "light_on" && !c.value) {
                                        page.requestControlWrite(snapshot.deviceId, "light_on", true, null, false);
                                    }
                                }
                            }
                        }
                    }
                    onActionTriggered: function (actionId, args, confirmPrompt, expectsReconnect) {
                        page.requestActionInvoke(page.activeDeviceId, actionId, args, confirmPrompt, expectsReconnect);
                    }
                    onCancelActionTriggered: function (cancelActionId) {
                        page.actionInvokeRequested(page.activeDeviceId, cancelActionId, {}, false, false);
                    }
                }
            }
        }
    }

    CardColorPicker {
        id: cardColorPicker
        objectName: "card-color-picker"
        microphoneMuted: Boolean(page.mixer?.input?.muted)
        translations: page.translations
        sectionSnapshot: (page.sectionSnapshot
            && String(page.sectionSnapshot.deviceId || "") === page.activeColorTargetDeviceId
            && String(page.sectionSnapshot.sectionId || "") === page.activeColorTargetSectionId)
            ? page.sectionSnapshot : null
        onClosed: {
            if (!page.section && page.activeColorTargetDeviceId) {
                page.sectionRequested(page.activeColorTargetDeviceId, "");
            }
            page.activeColorTargetDeviceId = "";
            page.activeColorTargetSectionId = "";
        }
        onApplyRequested: function (targetDeviceId, colors, mode) {
            function writeChanged(id, value) {
                if (cardColorPicker.findControlValue(id, null) !== value) {
                    page.requestControlWrite(targetDeviceId, id, value, null, false);
                }
            }
            for (const slot of Object.keys(colors)) {
                const parts = colors[slot];
                writeChanged(slot + "_r", parts[0]);
                writeChanged(slot + "_g", parts[1]);
                writeChanged(slot + "_b", parts[2]);
            }
            // Flow generates its own rainbow and ignores the selected base color.
            if (cardColorPicker.findControlValue("effect", "static") === "flow") {
                writeChanged("effect", "static");
            }
            // The driver can switch mode while writing a different color slot.
            // Reassert the final selection after those writes, even if it was active on open.
            const otherModeEdited = Object.keys(colors).some(slot => mode === "mic_color"
                ? slot !== "mic" : mode === "manual" ? slot !== "unmuted" : slot === "mic");
            if (otherModeEdited || cardColorPicker.findControlValue("link_mode", null) !== mode) {
                page.requestControlWrite(targetDeviceId, "link_mode", mode, null, false);
            }
            if (!cardColorPicker.findControlValue("light_on", true)) {
                writeChanged("light_on", true);
            }
        }
    }

    component PopupDeviceCard: DeviceOverview {
        id: deviceCard
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        pairedBoom: deviceCard.snapshot && deviceCard.snapshot === page.pairedMicrophone ? page.pairedBoomSnapshot : null
        function sectionDeviceId(sectionId) {
            return sectionId === "boom-link" && pairedBoom && !sections.some(s => s.id === sectionId)
                ? pairedBoom.device.id : deviceId;
        }
        artworkSource: page.assetForSnapshot(deviceCard.snapshot)
        showArtwork: page.showHeadsetArtwork
        showInlineControls: page.showInlineNoiseSettings
        showUpdateBanner: page.showFirmwareBanner
        suppressDriverNotice: offers.hasOffers
        busy: page.busy || page.pendingConfirm !== null
        translations: page.translations
        onSectionRequested: function (sectionId, fromHub) {
            if (deviceCard.snapshot && deviceCard.snapshot.device) {
                page.openSectionFor(deviceCard.sectionDeviceId(sectionId), sectionId, fromHub);
            }
        }
        onLightToggleRequested: function (currentOn) {
            if (deviceCard.lightingDevice) {
                page.requestControlWrite(deviceCard.lightingDevice.device.id, "light_on", !currentOn, null, false);
            }
        }
        onColorWheelRequested: function (sectionId) {
            if (deviceCard.snapshot && deviceCard.snapshot.device) {
                const devId = deviceCard.sectionDeviceId(sectionId);
                page.activeColorTargetDeviceId = devId;
                page.activeColorTargetSectionId = String(sectionId);
                // Reuse the section fetch channel without navigating away from the overview.
                page.sectionRequested(devId, String(sectionId));
                cardColorPicker.openFor(devId, String(sectionId));
            }
        }
        onSettingsHubRequested: {
            if (deviceCard.snapshot && deviceCard.snapshot.device) {
                page.openSettingsHubFor(deviceCard.snapshot.device.id);
            }
        }
        onControlChangeRequested: function (controlId, value, confirmPrompt, expectsReconnect) {
            if (deviceCard.snapshot && deviceCard.snapshot.device) {
                page.requestControlWrite(deviceCard.snapshot.device.id, controlId, value, confirmPrompt, expectsReconnect);
            }
        }
        onActionTriggered: function (actionId, args, confirmPrompt, expectsReconnect) {
            if (deviceCard.snapshot && deviceCard.snapshot.device) {
                page.requestActionInvoke(deviceCard.snapshot.device.id, actionId, args, confirmPrompt, expectsReconnect);
            }
        }
        onCancelActionTriggered: function (cancelActionId) {
            if (deviceCard.snapshot && deviceCard.snapshot.device) {
                page.actionInvokeRequested(deviceCard.snapshot.device.id, cancelActionId, {}, false, false);
            }
        }
    }
}
