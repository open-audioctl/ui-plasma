import QtQuick
import QtTest
import org.kde.kirigami as Kirigami
import "../contents/ui"
import "../contents/ui/ListUtil.js" as ListUtil

TestCase {
    name: "DevicePopupTests"
    width: 560
    height: 560
    visible: true
    when: windowShown

    // 1x1 valid PNG data URL for GetAsset rendering verification
    readonly property string samplePngDataUrl: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="

    function makeHeadsetSnapshot(overrides) {
        const base = {
            schemaVersion: "1.0",
            locale: "ru_RU",
            device: {
                id: "dev-headset-1",
                driverId: "example",
                kind: "headphones",
                vendor: "Acme Audio",
                model: "Studio Pro 1",
                displayName: "Acme Studio Pro 1",
                address: "AA:BB:CC:DD:EE:01",
                visual: {
                    themeIcon: "audio-headphones",
                    assetId: "acme/studio-pro-1"
                }
            },
            connected: true,
            writable: true,
            subtitle: "LDAC · HQ · 48 кГц",
            subtitleSectionId: "system.audio",
            primaryChoiceId: "noise_mode",
            outputNames: ["bluez_output.AA_BB_CC_DD_EE_01.1"],
            inputNames: ["bluez_input.AA_BB_CC_DD_EE_01.1"],
            metrics: [
                {
                    id: "main_battery",
                    kind: "battery",
                    shortLabel: "Заряд",
                    label: "Аккумулятор",
                    valueText: "85%",
                    percent: 85,
                    state: "normal",
                    tooltip: "Аккумулятор: 85%"
                }
            ],
            quickControls: [
                {
                    id: "noise_mode",
                    kind: "choice",
                    label: "Режим шумоподавления",
                    writable: true,
                    value: "anc",
                    presentation: "segmented",
                    options: [
                        { value: "anc", label: "ANC", icon: "audio-volume-muted" },
                        { value: "ambient", label: "Прозрачность", icon: "audio-volume-medium" },
                        { value: "off", label: "Выкл.", icon: "audio-volume-low" }
                    ]
                },
                {
                    id: "auto_ambient",
                    kind: "toggle",
                    label: "Автопрозрачность",
                    writable: true,
                    value: false
                }
            ],
            notices: [
                {
                    id: "upd-1",
                    severity: "positive",
                    category: "update_available",
                    text: "Доступно обновление ПО 2.0.0",
                    actions: [
                        { sectionId: "updates", label: "Открыть…" }
                    ]
                }
            ],
            sections: [
                { id: "noise", title: "Окружение", subtitle: "Шумоподавление и прозрачность", icon: "audio-volume-medium", badge: false },
                { id: "system.audio", title: "Аудио ПК", subtitle: "Профиль и кодек", icon: "audio-card", badge: false },
                { id: "updates", title: "Обновления", subtitle: "Доступна версия 2.0.0", icon: "system-software-update", badge: true, refreshActionId: "check_updates" }
            ]
        };
        return Object.assign(base, overrides || ({}));
    }

    function makeMicrophoneSnapshot() {
        return {
            schemaVersion: "1.0",
            locale: "ru_RU",
            device: {
                id: "dev-mic-1",
                driverId: "example",
                kind: "microphone",
                vendor: "Broadcast Labs",
                model: "USB Mic M1",
                displayName: "Broadcast USB Mic M1",
                address: "usb:1234:5678",
                visual: {
                    themeIcon: "audio-input-microphone"
                }
            },
            connected: true,
            writable: true,
            subtitle: "48 кГц · Кардиоида",
            inputNames: ["alsa_input.usb-1234-5678"],
            metrics: [
                {
                    id: "gain_level",
                    kind: "level",
                    shortLabel: "Гейн",
                    label: "Усиление",
                    valueText: "18 дБ",
                    percent: 50,
                    state: "normal",
                    tooltip: "Усиление: 18 дБ"
                }
            ],
            quickControls: [
                {
                    id: "pattern",
                    kind: "choice",
                    label: "Диаграмма направленности",
                    writable: true,
                    value: "cardioid",
                    presentation: "segmented",
                    options: [
                        { value: "cardioid", label: "Кардиоида", icon: "audio-input-microphone" },
                        { value: "omni", label: "Круговая", icon: "audio-input-microphone" }
                    ]
                },
                {
                    id: "gain",
                    kind: "range",
                    label: "Усиление микрофона",
                    writable: true,
                    value: 18,
                    min: 0,
                    max: 36,
                    step: 1,
                    unit: "дБ"
                }
            ],
            notices: [],
            sections: [
                { id: "capture", title: "Запись", subtitle: "Усиление, диаграмма и сброс", icon: "audio-input-microphone", badge: false }
            ]
        };
    }

    // Pure middle-click primaryChoiceId helper mirroring main.qml
    function nextPrimaryChoiceWrite(snapshot) {
        if (!snapshot || !snapshot.device || !snapshot.device.id || !snapshot.primaryChoiceId) {
            return null;
        }
        const choiceId = String(snapshot.primaryChoiceId);
        const controls = Array.isArray(snapshot.quickControls) ? snapshot.quickControls : [];
        const ctrl = controls.find(function (c) {
            return c && String(c.id) === choiceId;
        });
        if (!ctrl || ctrl.kind !== "choice" || ctrl.writable !== true || !Array.isArray(ctrl.options) || ctrl.options.length < 2) {
            return null;
        }
        const safeOptions = ctrl.options.filter(function (o) { return o && !o.confirm; });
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

    DevicePopup {
        id: popup
        mixer: Sound {}
        width: 392
        height: 480
        overviews: []
        assetUrls: ({ "acme/studio-pro-1": samplePngDataUrl })
    }

    Component {
        id: installerFixture
        InstallController {
            source: RecommendationSource {}
            overviews: popup.overviews
            environment: ({ family: "arch", distribution: "arch", architecture: "x86_64",
                paru: true, terminal: "konsole", installed: {} })
        }
    }

    readonly property string offeredModel: "razer/hammerhead-v3-hyperspeed"

    function showOffer() {
        const controller = createTemporaryObject(installerFixture, this);
        verify(controller);
        const support = controller.source.support;
        support.active = true;
        support.status = "absent";
        support.publish([{ modelId: offeredModel, driverId: "razer", transport: "usb_hid",
            role: "dongle", state: "missing", reason: "base_missing" }]);
        popup.installer = controller;
        waitForRendering(popup);
        const button = findChild(popup, "offer-install-" + offeredModel);
        verify(button && button.visible);
        return button;
    }

    function bindOffer(deviceKey) {
        const support = popup.installer.source.support;
        support.status = "ready";
        support.publish([Object.assign({}, support.records[0], {
            state: "bound", reason: "ready", deviceKey: deviceKey
        })]);
    }

    function offeredHeadset(id) {
        const headset = makeHeadsetSnapshot({ inputNames: [], outputNames: [] });
        headset.device.id = id;
        headset.device.driverId = "razer";
        headset.device.model = "hammerhead-v3-hyperspeed";
        headset.device.displayName = "Razer Hammerhead V3 HyperSpeed";
        return headset;
    }

    SignalSpy {
        id: controlSpy
        target: popup
        signalName: "controlChangeRequested"
    }

    SignalSpy {
        id: actionSpy
        target: popup
        signalName: "actionInvokeRequested"
    }

    SignalSpy {
        id: sectionSpy
        target: popup
        signalName: "sectionRequested"
    }

    function init() {
        popup.width = 392;
        popup.popupWidth = 392;
        popup.showMicrophone = true;
        popup.showHeadsetArtwork = true;
        popup.showInlineNoiseSettings = true;
        popup.showFirmwareBanner = true;
        popup.confirmDisruptiveChanges = true;
        popup.autoSwitchToActiveOutput = true;
        popup.selectedOutputDeviceId = "";
        popup.selectedInputDeviceId = "";
        popup.sectionSnapshot = null;
        popup.overviews = [makeHeadsetSnapshot()];
        popup.reset();
        controlSpy.clear();
        actionSpy.clear();
        sectionSpy.clear();
        waitForRendering(popup);
    }

    function cleanup() {
        popup.installer = null;
    }

    function test_offer_replaces_empty_stream_message_but_preserves_mixer_and_route() {
        popup.overviews = [];
        const output = popup.mixer.output;
        const input = popup.mixer.input;
        const playback = findChild(popup, "playback-stream");
        const recording = findChild(popup, "recording-stream");
        const empty = findChild(popup, "empty-streams");
        compare(empty.visible, !playback && !recording);
        const button = showOffer();
        verify(!empty.visible);
        verify(findChild(popup, "sound-card").visible);
        if (playback) {
            verify(playback.visible);
        }
        if (recording) {
            verify(recording.visible);
        }

        mouseClick(findChild(popup, "tab-1"));
        verify(!button.visible);
        compare(empty.visible, !playback && !recording);
        bindOffer(0);
        popup.overviews = [offeredHeadset("new-output")];
        waitForRendering(popup);
        compare(popup.tab, 1);
        compare(popup.mixer.output, output);
        compare(popup.mixer.input, input);
        verify(!findChild(popup, "output-device-card").visible);
        mouseClick(findChild(popup, "tab-0"));
        verify(findChild(popup, "output-device-card").visible);
    }

    function test_offer_suppresses_only_generic_driver_notice() {
        const system = makeHeadsetSnapshot({ notices: [
            { id: "system.no_driver", text: "Generic sound controls", severity: "info", actions: [] },
            { id: "system.endpoint_conflict", text: "Endpoint conflict", severity: "warning", actions: [] }
        ] });
        system.device.driverId = "system";
        popup.overviews = [system];
        waitForRendering(popup);
        verify(findChild(popup, "notice-system.no_driver").visible);
        showOffer();
        compare(findChild(popup, "notice-system.no_driver"), null);
        verify(findChild(popup, "notice-system.endpoint_conflict").visible);
        mouseClick(findChild(popup, "offer-later-" + offeredModel));
        tryVerify(function () { return findChild(popup, "notice-system.no_driver") !== null; });
    }

    function test_focused_offer_moves_to_matching_physical_device_without_switching_output() {
        popup.autoSwitchToActiveOutput = false;
        popup.selectedOutputDeviceId = "dev-headset-1";
        const button = showOffer();
        button.forceActiveFocus(Qt.TabFocusReason);
        verify(button.activeFocus);
        bindOffer(2);
        popup.overviews = [makeHeadsetSnapshot(), offeredHeadset("left-desk"), offeredHeadset("right-desk")];
        waitForRendering(popup);
        const first = findChild(popup, "device-card-left-desk");
        const second = findChild(popup, "device-card-right-desk");
        verify(first && first.visible && second && second.visible);
        const heading = findChild(second, "device-name");
        tryCompare(heading, "activeFocus", true);
        compare(popup.primaryOutputSnapshot.device.id, "dev-headset-1");
        compare(popup.tab, 0);
        const top = heading.mapToItem(popup, 0, 0).y;
        verify(top >= popup.header.height && top + heading.height <= popup.height);
        mouseClick(findChild(second, "open-device-settings"));
        tryCompare(popup, "settingsHubOpen", true);
        compare(popup.activeDeviceId, "right-desk");
    }

    function test_offer_replacement_preserves_focus_outside_the_offer() {
        popup.overviews = [];
        showOffer();
        const tab = findChild(popup, "tab-0");
        tab.forceActiveFocus(Qt.TabFocusReason);
        verify(tab.activeFocus);
        popup.overviews = [offeredHeadset("headset")];
        bindOffer(0);
        waitForRendering(popup);
        verify(findChild(popup, "output-device-card").visible);
        verify(tab.activeFocus);
    }

    function test_back_cancels_confirm_gated_profile_without_writing() {
        const confirmPrompt = {
            severity: "warning",
            text: "Включить микрофон гарнитуры? Качество воспроизведения снизится.",
            confirmLabel: "Переключить",
            cancelLabel: "Отмена"
        };
        popup.sectionSnapshot = {
            schemaVersion: "1.0",
            locale: "ru_RU",
            deviceId: "dev-headset-1",
            sectionId: "system.audio",
            notices: [],
            groups: [
                {
                    id: "audio_profile",
                    controls: [
                        {
                            id: "system.profile",
                            kind: "choice",
                            label: "Аудиопрофиль ПК",
                            writable: true,
                            value: "a2dp",
                            presentation: "dropdown",
                            options: [
                                { value: "a2dp", label: "Музыка · LDAC" },
                                { value: "hfp", label: "Гарнитура · HFP", confirm: confirmPrompt }
                            ]
                        }
                    ]
                }
            ]
        };

        const outCard = findChild(popup, "output-device-card");
        mouseClick(findChild(outCard, "subtitle-shortcut"));
        tryVerify(function () {
            return popup.section !== null && popup.section.id === "system.audio";
        });

        const profileCtrl = findChild(popup, "control-system.profile");
        verify(profileCtrl !== null);
        waitForRendering(profileCtrl);
        mouseClick(findChild(profileCtrl, "choiceButton"));
        const menu = findChild(profileCtrl, "choiceMenu");
        tryVerify(function () { return menu.opened; });
        mouseClick(menu.itemAt(1));
        tryVerify(function () { return popup.pendingConfirm !== null; });

        // Pressing Back cancels pending confirmation without writing
        mouseClick(findChild(popup, "back"));
        compare(popup.pendingConfirm, null);
        compare(controlSpy.count, 0);
        // Opened via subtitle shortcut (not hub), so Back returns straight to Sound tab
        compare(popup.settingsHubOpen, false);
        compare(popup.section, null);
    }

    function test_charging_bolt_cached_unavailable_and_zero_percent_metrics() {
        // Single-unit 0% live charging -> lightning bolt visible
        popup.overviews = [makeHeadsetSnapshot({
            metrics: [
                { id: "bat", kind: "battery", shortLabel: "Заряд", label: "Заряд", valueText: "0%", percent: 0, state: "charging", charging: true, tooltip: "0% зарядка" }
            ]
        })];
        waitForRendering(popup);
        const outCard = findChild(popup, "output-device-card");
        const bolt = findChild(outCard, "charging-state");
        const valLbl = findChild(outCard, "single-battery-value");
        tryCompare(bolt, "visible", true);
        compare(valLbl.text, "0%");

        // Unavailable hides lightning bolt
        popup.overviews = [makeHeadsetSnapshot({
            metrics: [
                { id: "bat", kind: "battery", shortLabel: "Заряд", label: "Заряд", valueText: "—", state: "unavailable", tooltip: "Нет данных" }
            ]
        })];
        waitForRendering(popup);
        tryCompare(bolt, "visible", false);
        compare(valLbl.text, "—");

        // Multi-metric TWS row distinguishes live, cached+charging, and unavailable
        popup.overviews = [makeHeadsetSnapshot({
            metrics: [
                { id: "left", kind: "battery", shortLabel: "Л", label: "Левый", valueText: "88%", percent: 88, state: "cached", charging: true, tooltip: "Левый: 88% (кеш, зарядка)" },
                { id: "right", kind: "battery", shortLabel: "П", label: "Правый", valueText: "93%", percent: 93, state: "normal", charging: false, tooltip: "Правый: 93%" },
                { id: "case", kind: "battery", shortLabel: "Кейс", label: "Кейс", valueText: "—", state: "unavailable", tooltip: "Кейс: нет данных" }
            ]
        })];
        waitForRendering(popup);
        const leftTile = findChild(outCard, "metric-left");
        const rightTile = findChild(outCard, "metric-right");
        const caseTile = findChild(outCard, "metric-case");
        verify(leftTile !== null && rightTile !== null && caseTile !== null);
        verify(leftTile.opacity < rightTile.opacity);
        verify(caseTile.opacity < leftTile.opacity);
        const leftBolt = findChild(leftTile, "charging-state-left");
        const rightBolt = findChild(rightTile, "charging-state-right");
        verify(leftBolt !== null && leftBolt.visible);
        verify(rightBolt !== null && !rightBolt.visible);
    }

    function test_artwork_get_asset_fallback_and_hidden_gear_when_no_sections() {
        const outCard = findChild(popup, "output-device-card");
        const img = findChild(outCard, "device-artwork-image");
        const fallbackIcon = findChild(outCard, "device-artwork-icon");
        tryVerify(function () { return img.visible && !fallbackIcon.visible; });

        popup.showHeadsetArtwork = false;
        tryVerify(function () { return !img.visible && fallbackIcon.visible; });
        compare(fallbackIcon.source.toString(), "audio-headphones");
        popup.showHeadsetArtwork = true;

        // Device without sections MUST hide settings gear
        const gear = findChild(outCard, "open-device-settings");
        verify(gear.visible);
        popup.overviews = [makeHeadsetSnapshot({ sections: [] })];
        waitForRendering(popup);
        compare(gear.visible, false);
    }

    function test_notice_section_navigation_banner_toggle_and_inline_controls() {
        const outCard = findChild(popup, "output-device-card");

        // showInlineNoiseSettings=false keeps primaryChoiceId visible and hides other quickControls
        popup.showInlineNoiseSettings = false;
        waitForRendering(popup);
        verify(findChild(outCard, "control-noise_mode") !== null);
        compare(findChild(outCard, "control-auto_ambient"), null);
        popup.showInlineNoiseSettings = true;
        waitForRendering(popup);
        verify(findChild(outCard, "control-auto_ambient") !== null);

        // showFirmwareBanner=false hides update_available notice while keeping operation notice & section badge
        popup.overviews = [makeHeadsetSnapshot({
            notices: [
                { id: "upd-1", severity: "positive", category: "update_available", text: "Доступно обновление 2.0.0", actions: [{ sectionId: "updates", label: "Открыть" }] },
                { id: "op-1", severity: "info", category: "operation", text: "Выполняется обновление: 40%", actions: [{ sectionId: "updates", label: "Ход" }] }
            ]
        })];
        popup.showFirmwareBanner = false;
        waitForRendering(popup);
        compare(findChild(outCard, "notice-upd-1"), null);
        verify(findChild(outCard, "notice-op-1") !== null);
        verify(findChild(outCard, "hub-section-badge").visible);

        // NoticeAction.sectionId navigates locally WITHOUT invoking any D-Bus action
        const opNotice = findChild(outCard, "notice-op-1");
        verify(opNotice.actions.length === 1);
        const navAction = opNotice.actions[0];
        compare(navAction.objectName, "notice-section-action-updates");
        navAction.trigger();
        tryVerify(function () { return popup.section !== null && popup.section.id === "updates"; });
        compare(actionSpy.count, 0);
    }

    function test_seamlessly_switches_from_headset_to_unknown_usb_microphone() {
        // Switch entirely to a USB microphone snapshot with unknown control & section IDs
        popup.overviews = [makeMicrophoneSnapshot()];
        popup.sectionSnapshot = {
            schemaVersion: "1.0",
            locale: "ru_RU",
            deviceId: "dev-mic-1",
            sectionId: "capture",
            notices: [],
            groups: [
                {
                    id: "capture_main",
                    title: "Параметры захвата",
                    controls: [
                        { id: "gain", kind: "range", label: "Усиление", writable: true, value: 18, min: 0, max: 36, step: 1, unit: "дБ" },
                        { id: "factory_reset", kind: "action", label: "Сброс настроек", writable: true, buttonLabel: "Сбросить", emphasis: "destructive", confirm: { severity: "warning", text: "Сбросить микрофон?", confirmLabel: "Сбросить", cancelLabel: "Отмена" } }
                    ]
                }
            ]
        };
        waitForRendering(popup);

        const outCard = findChild(popup, "output-device-card");
        compare(findChild(outCard, "device-name").text, "Broadcast USB Mic M1");
        verify(findChild(outCard, "control-pattern") !== null);
        verify(findChild(outCard, "control-gain") !== null);

        // Open hub -> open unknown section "capture" -> trigger factory_reset confirm
        mouseClick(findChild(outCard, "open-device-settings"));
        tryCompare(popup, "settingsHubOpen", true);
        const capTile = findChild(popup, "open-section-capture");
        verify(capTile !== null && capTile.visible);
        mouseClick(capTile);
        tryVerify(function () { return popup.section !== null && popup.section.id === "capture"; });

        const resetCtrl = findChild(popup, "control-factory_reset");
        verify(resetCtrl !== null);
        mouseClick(findChild(resetCtrl, "actionButton"));
        tryVerify(function () { return popup.pendingConfirm !== null; });
        findChild(popup, "confirm-accept-action").trigger();
        compare(actionSpy.count, 1);
        compare(actionSpy.signalArguments[0][0], "dev-mic-1");
        compare(actionSpy.signalArguments[0][1], "factory_reset");
        compare(actionSpy.signalArguments[0][3], true);
    }

    function test_dual_output_and_independent_input_blocks_and_empty_daemon_mode() {
        // Single headset covering both output & input -> shown once (no duplicate input block)
        popup.overviews = [makeHeadsetSnapshot()];
        waitForRendering(popup);
        verify(findChild(popup, "output-device-card").visible);
        verify(!findChild(popup, "input-device-card").visible);

        // Headset + independent USB microphone -> both blocks visible without duplication
        popup.overviews = [makeHeadsetSnapshot(), makeMicrophoneSnapshot()];
        waitForRendering(popup);
        verify(findChild(popup, "output-device-card").visible);
        verify(findChild(popup, "input-device-card").visible);
        compare(findChild(findChild(popup, "input-device-card"), "device-name").text, "Broadcast USB Mic M1");

        // Daemon absent (empty overviews) -> Sound & Mixer tabs remain functional
        popup.overviews = [];
        waitForRendering(popup);
        verify(findChild(popup, "sound-card").visible);
        verify(!findChild(popup, "output-device-card").visible);
        mouseClick(findChild(popup, "tab-1"));
        compare(popup.tab, 1);
        mouseClick(findChild(popup, "tab-0"));
        compare(popup.tab, 0);
    }

    function test_compact_output_row_and_hub_back_navigation() {
        const soundCard = findChild(popup, "sound-card");
        verify(soundCard !== null);
        const outputRow = findChild(soundCard, "output");
        const inputRow = findChild(soundCard, "input");
        verify(outputRow !== null && inputRow !== null);
        compare(outputRow.compact, true);
        compare(inputRow.compact, true);

        const outCompactPicker = findChild(outputRow, "compact-device-picker");
        const inCompactPicker = findChild(inputRow, "compact-device-picker");
        const outSlider = findChild(outputRow, "level");
        const inSlider = findChild(inputRow, "level");
        const outLegacyPicker = findChild(outputRow, "device-picker");
        verify(outCompactPicker !== null && outCompactPicker.visible);
        verify(inCompactPicker !== null && inCompactPicker.visible);
        verify(outSlider !== null && inSlider !== null);
        verify(outLegacyPicker !== null && !outLegacyPicker.visible);

        // Stacked Audio Output & Microphone rows must share identical picker width and slider geometry
        waitForRendering(popup);
        compare(Math.round(outCompactPicker.width), Math.round(inCompactPicker.width));
        compare(Math.round(outSlider.mapToItem(soundCard, 0, 0).x), Math.round(inSlider.mapToItem(soundCard, 0, 0).x));
        compare(Math.round(outSlider.width), Math.round(inSlider.width));
        verify(outSlider.width > 80);

        verify(inputRow.y - outputRow.y - outputRow.height <= soundCard.spacing + 1);

        // Open hub -> section -> back returns to hub -> back returns to Sound tab
        const outCard = findChild(popup, "output-device-card");
        mouseClick(findChild(outCard, "open-device-settings"));
        tryCompare(popup, "settingsHubOpen", true);
        verify(popup.header.inSection);

        const noiseTile = findChild(popup, "open-section-noise");
        verify(noiseTile !== null);
        tryVerify(function () { return noiseTile.visible && noiseTile.width > 0 && noiseTile.height > 0; });
        waitForRendering(popup);
        mouseClick(noiseTile);
        tryVerify(function () { return popup.section !== null && popup.section.id === "noise"; });
        compare(popup.settingsHubOpen, false);

        mouseClick(findChild(popup, "back"));
        tryCompare(popup, "settingsHubOpen", true);
        compare(popup.section, null);

        mouseClick(findChild(popup, "back"));
        tryCompare(popup, "settingsHubOpen", false);
        compare(popup.header.inSection, false);
    }

    function test_middle_click_cycles_primary_choice_and_noop_when_absent() {
        const snap = makeHeadsetSnapshot();
        const w1 = nextPrimaryChoiceWrite(snap);
        verify(w1 !== null);
        compare(w1.controlId, "noise_mode");
        compare(w1.value, "ambient");

        // Absent primaryChoiceId -> no-op
        const noPrimary = makeHeadsetSnapshot({ primaryChoiceId: undefined });
        compare(nextPrimaryChoiceWrite(noPrimary), null);
    }

    function test_prefers_hardware_driver_over_system_on_node_tie() {
        const nodeName = "bluez_output.AA_BB_CC_DD_EE_01.1";
        const systemSnap = makeHeadsetSnapshot({
            device: {
                id: "system-out-1",
                driverId: "system",
                kind: "headphones",
                vendor: "System",
                model: "Generic Audio",
                displayName: "System Generic Audio",
                visual: { themeIcon: "audio-headphones" }
            },
            outputNames: [nodeName]
        });
        const hwSnap = makeHeadsetSnapshot({
            device: {
                id: "hw-out-1",
                driverId: "example",
                kind: "headphones",
                vendor: "Acme Audio",
                model: "Studio Pro 1",
                displayName: "Acme Studio Pro 1",
                visual: { themeIcon: "audio-headphones" }
            },
            outputNames: [nodeName]
        });

        // System snapshot listed first -> hardware driver MUST still win on tie
        const matched = ListUtil.matchSnapshotByNode([systemSnap, hwSnap], "outputNames", nodeName, "");
        verify(matched !== null);
        compare(matched.device.id, "hw-out-1");

        // When only system matches, system snapshot is returned
        const sysOnly = ListUtil.matchSnapshotByNode([systemSnap], "outputNames", nodeName, "");
        verify(sysOnly !== null);
        compare(sysOnly.device.id, "system-out-1");

        // Popup fallback prefers hardware driver over system when order has system first
        popup.overviews = [systemSnap, hwSnap];
        waitForRendering(popup);
        verify(popup.primaryOutputSnapshot !== null);
        compare(popup.primaryOutputSnapshot.device.id, "hw-out-1");
    }

    function test_multiple_input_devices_switcher() {
        const mic1 = makeMicrophoneSnapshot();
        const mic2 = {
            schemaVersion: "1.0",
            locale: "ru_RU",
            device: {
                id: "dev-mic-2",
                driverId: "example",
                kind: "microphone",
                vendor: "Studio Gear",
                model: "Condenser X2",
                displayName: "Studio Condenser X2",
                address: "usb:2345:6789",
                visual: { themeIcon: "audio-input-microphone" }
            },
            connected: true,
            writable: true,
            subtitle: "96 кГц",
            inputNames: ["alsa_input.usb-2345-6789"],
            metrics: [],
            quickControls: [],
            notices: [],
            sections: []
        };

        // Single independent input device -> input switcher hidden
        popup.overviews = [makeHeadsetSnapshot(), mic1];
        waitForRendering(popup);
        const inCard = findChild(popup, "input-device-card");
        const inSwitcher = findChild(inCard, "device-switcher");
        verify(inCard.visible);
        compare(inSwitcher.visible, false);

        // Two independent input devices -> input switcher visible and switches active input card
        popup.overviews = [makeHeadsetSnapshot(), mic1, mic2];
        waitForRendering(popup);
        compare(inSwitcher.visible, true);
        compare(findChild(inCard, "device-name").text, "Broadcast USB Mic M1");

        popup.selectManualInputDevice("dev-mic-2");
        waitForRendering(popup);
        compare(popup.independentInputSnapshot.device.id, "dev-mic-2");
        compare(findChild(inCard, "device-name").text, "Studio Condenser X2");
    }

    function test_mic_and_boom_share_row_and_color_wheel_opens_picker() {
        const boomSnap = {
            schemaVersion: "1.0",
            locale: "en",
            device: {
                id: "boom-arm-1",
                driverId: "fifine",
                kind: "audio_interface",
                vendor: "FIFINE",
                model: "bm66pro",
                displayName: "FIFINE BM66PRO",
                visual: { themeIcon: "color-picker" }
            },
            connected: true,
            writable: true,
            outputNames: [],
            subtitle: "Boom arm: Mute sync",
            subtitleSectionId: "boom-link",
            metrics: [],
            quickControls: [],
            sections: [
                { id: "boom-link", title: "Lighting", subtitle: "Color sync and effects", icon: "color-picker", badge: true }
            ]
        };
        // Discovery order must not turn a lighting accessory into an output card.
        const micSnap = makeMicrophoneSnapshot();
        micSnap.device.vendor = "fifine";
        micSnap.device.displayName = "FIFINE AM8";
        micSnap.subtitle = "Boom arm: Mute sync";
        micSnap.subtitleSectionId = "boom-link";
        micSnap.sections = [
            { id: "mic", title: "Microphone", subtitle: "Gain", icon: "audio-input-microphone", badge: false },
            { id: "boom-link", title: "Boom arm lighting", subtitle: "Color sync", icon: "color-picker", badge: true }
        ];
        popup.overviews = [boomSnap, makeHeadsetSnapshot(), micSnap];
        waitForRendering(popup);

        const micCard = findChild(popup, "input-device-card");
        const outCard = findChild(popup, "output-device-card");
        verify(micCard && micCard.visible);
        compare(micCard.width, outCard.width);
        for (const name of ["device-artwork-frame", "device-name", "open-device-settings"]) {
            const micItem = findChild(micCard, name);
            const headsetItem = findChild(outCard, name);
            compare(micItem.mapToItem(popup, 0, 0).x, headsetItem.mapToItem(popup, 0, 0).x);
        }
        compare(findChild(micCard, "device-artwork-frame").width, findChild(outCard, "device-artwork-frame").width);
        compare(findChild(micCard, "subtitle-shortcut").text, "BM66PRO");
        for (const card of [outCard, micCard]) {
            const shortcut = findChild(card, "subtitle-shortcut");
            const content = shortcut.contentItem;
            const x = content.mapToItem(card, 0, 0).x;
            mouseMove(shortcut, shortcut.width / 2, shortcut.height / 2);
            tryCompare(shortcut, "hovered", true);
            verify(content.x > 0 && content.x + content.width < shortcut.width);
            compare(content.mapToItem(card, 0, 0).x, x);
            compare(x, findChild(card, "device-name").mapToItem(card, 0, 0).x);
        }
        verify(findChild(micCard, "inline-level-value").visible);
        compare(findChild(micCard, "inline-level-value").text, "18 дБ");
        verify(!findChild(micCard, "metrics-row").visible);
        compare(findChild(popup, "device-card-boom-arm-1"), null);
        verify(!findChild(micCard, "hub-section-badge").visible);
        const razerWheel = findChild(outCard, "card-color-wheel-button");
        verify(!razerWheel || !razerWheel.visible);

        const boomLightBtn = findChild(micCard, "card-light-toggle-button");
        verify(boomLightBtn && boomLightBtn.visible);
        controlSpy.clear();
        mouseClick(boomLightBtn);
        compare(controlSpy.count, 1);
        compare(controlSpy.signalArguments[0][0], "boom-arm-1");
        compare(controlSpy.signalArguments[0][1], "light_on");
        compare(controlSpy.signalArguments[0][2], false);

        const micWheel = findChild(micCard, "card-color-wheel-button");
        verify(micWheel && micWheel.visible);
        compare(micWheel.display, 0); // AbstractButton.IconOnly — no text label drawn

        sectionSpy.clear();
        controlSpy.clear();
        mouseClick(micWheel);
        compare(popup.section, null);
        verify(!popup.settingsHubOpen);
        compare(sectionSpy.count, 1);
        compare(sectionSpy.signalArguments[0][0], "dev-mic-1");
        compare(sectionSpy.signalArguments[0][1], "boom-link");

        const picker = findChild(popup, "card-color-picker");
        verify(picker !== null);
        tryVerify(function () { return picker.opened; });

        // The first section reply can arrive after the popup has finished opening.
        verify(!findChild(picker, "color-picker-apply").enabled);
        popup.sectionSnapshot = {
            deviceId: "dev-mic-1", sectionId: "boom-link",
            groups: [{ controls: [
                { id: "link_mode", value: "mic_color" },
                { id: "mic_r", value: 255 }, { id: "mic_g", value: 128 }, { id: "mic_b", value: 0 }
            ] }]
        };
        tryCompare(picker, "activeSlot", "mic");
        compare(picker.pickedHex, "#ff8000");

        // Applying a mute color must also leave fixed-color mode.
        mouseClick(findChild(picker, "color-slot-muted"));
        compare(picker.activeSlot, "muted");
        picker.setHue(0.5);
        picker.setSv(1.0, 1.0);
        controlSpy.clear();
        mouseClick(findChild(picker, "color-picker-apply"));
        tryVerify(function () { return !picker.opened; });
        compare(controlSpy.count, 4);
        compare(controlSpy.signalArguments[3][1], "link_mode");
        compare(controlSpy.signalArguments[3][2], "mute_sync");
        compare(controlSpy.signalArguments[0][0], "dev-mic-1");
        compare(controlSpy.signalArguments[0][1], "muted_r");
        compare(controlSpy.signalArguments[0][2], 0);
        compare(controlSpy.signalArguments[1][1], "muted_g");
        compare(controlSpy.signalArguments[1][2], 255);
        compare(controlSpy.signalArguments[2][1], "muted_b");
        compare(controlSpy.signalArguments[2][2], 255);
        compare(sectionSpy.signalArguments[sectionSpy.count - 1][1], "");

        popup.sectionSnapshot = null;
        mouseClick(micWheel);
        tryVerify(() => picker.opened);
        popup.sectionSnapshot = {
            deviceId: "dev-mic-1", sectionId: "boom-link",
            groups: [{ controls: [
                { id: "link_mode", value: "mute_sync" }, { id: "effect", value: "flow" },
                { id: "light_on", value: false }, { id: "mic_r", value: 1 },
                { id: "mic_g", value: 2 }, { id: "mic_b", value: 3 }
            ] }]
        };
        tryCompare(picker, "initialized", true);
        mouseClick(findChild(picker, "color-slot-mic"));
        compare(picker.pickedHex, "#010203");
        controlSpy.clear();
        mouseClick(findChild(picker, "color-picker-apply"));
        tryVerify(() => !picker.opened);
        compare(controlSpy.signalArguments.map(args => [args[1], args[2]]),
            [["effect", "static"], ["link_mode", "mic_color"], ["light_on", true]]);

        mouseClick(findChild(micCard, "subtitle-shortcut"));
        tryCompare(popup, "activeDeviceId", "dev-mic-1");
        compare(popup.section.id, "boom-link");
        popup.navigateBack();
        popup.overviews = [makeHeadsetSnapshot(), micSnap];
        waitForRendering(popup);
        verify(!boomLightBtn.visible && !micWheel.visible);
        verify(!findChild(micCard, "subtitle-shortcut").visible);
        verify(findChild(micCard, "inline-level-value").visible);

        // Without an output or a microphone-specific lighting section the arm owns the shortcut.
        popup.overviews = [boomSnap, makeMicrophoneSnapshot()];
        waitForRendering(popup);
        compare(findChild(outCard, "device-name").text, "Broadcast USB Mic M1");
        verify(findChild(outCard, "card-light-toggle-button").visible);
        compare(findChild(outCard, "subtitle-shortcut").text, "FIFINE BM66PRO");
        mouseClick(findChild(outCard, "subtitle-shortcut"));
        tryCompare(popup, "activeDeviceId", "boom-arm-1");
        compare(popup.section.id, "boom-link");
    }

    function lightingSnapshot(mode) {
        const groups = [
            { id: "link-mode", title: "Driver mode", controls: [
                { id: "link_mode", kind: "choice", value: mode, writable: true,
                  hint: "driver mode hint",
                  options: [
                      {value: "manual", label: "Driver custom", hint: "driver custom hint"},
                      {value: "mute_sync", label: "Driver sync", hint: "driver sync hint"},
                      {value: "mic_color", label: "Driver fixed", hint: "driver fixed hint"}
                  ] },
                { id: "light_on", kind: "toggle", value: true, writable: true },
                { id: "effect", kind: "choice", value: "static", writable: true }
            ] },
            { id: "link-mute-sync", title: "Driver mute sync", controls: [] }
        ];
        for (const prefix of ["unmuted", "muted", "mic"]) {
            groups.push({ id: "link-" + prefix, title: "Driver " + prefix, controls: [
                { id: prefix + "_preset", kind: "choice", value: "custom", writable: true,
                  hint: "driver preset hint" },
                ...["r", "g", "b"].map((c, i) => ({ id: prefix + "_" + c, kind: "range", value: 10 + i,
                    writable: true, min: 0, max: 255, step: 1 }))
            ] });
        }
        groups.push({ id: "link-effect", title: "Driver effect", controls: [] });
        return {deviceId: "dev-mic-1", sectionId: "boom-link", groups: groups};
    }

    function openLighting(mode) {
        const mic = makeMicrophoneSnapshot();
        mic.sections = [{id: "boom-link", title: "Boom arm lighting"}];
        popup.overviews = [mic];
        popup.openSectionFor("dev-mic-1", "boom-link", true);
        popup.sectionSnapshot = lightingSnapshot(mode);
        waitForRendering(popup);
    }

    function test_lighting_first_edit_survives_refresh_and_keeps_manual_mode() {
        openLighting("manual");
        const button = findChild(popup, "edit-color-unmuted");
        verify(button && button.visible);
        verify(!findChild(popup, "control-muted_r"));
        verify(!findChild(popup, "control-mic_r"));
        mouseClick(button);
        const picker = findChild(popup, "card-color-picker");
        tryVerify(() => picker.opened && picker.initialized);
        compare(picker.pickedHex, "#0a0b0c");
        const red = findChild(picker.contentItem, "color-channel-r");
        verify(red && red.visible);
        mousePress(red, red.width / 2, red.height / 2);
        popup.sectionSnapshot = lightingSnapshot("manual");
        mouseMove(red, red.width - 1, red.height / 2);
        mouseRelease(red, red.width - 1, red.height / 2);
        compare(picker.pickedHex, "#ff0b0c");
        compare(controlSpy.count, 0);
        mouseClick(findChild(picker, "color-picker-apply"));
        tryVerify(() => !picker.opened);
        compare(controlSpy.signalArguments.map(args => [args[0], args[1], args[2]]),
            [["dev-mic-1", "unmuted_r", 255]]);
        compare(popup.section.id, "boom-link");
    }

    function test_lighting_fixed_and_mute_drafts_commit_together() {
        openLighting("mic_color");
        const button = findChild(popup, "edit-color-mic");
        verify(button && button.visible);
        mouseClick(button);
        const picker = findChild(popup, "card-color-picker");
        tryVerify(() => picker.opened && picker.initialized);
        compare(picker.activeSlot, "mic");
        picker.setHue(0);
        picker.setSv(1, 1);
        mouseClick(findChild(picker, "color-slot-muted"));
        picker.setHue(0.5);
        picker.setSv(1, 1);
        mouseClick(findChild(picker, "color-picker-apply"));
        tryVerify(() => !picker.opened);
        compare(controlSpy.signalArguments.map(args => [args[1], args[2]]), [
            ["mic_r", 255], ["mic_g", 0], ["mic_b", 0],
            ["muted_r", 0], ["muted_g", 255], ["muted_b", 255], ["link_mode", "mute_sync"]
        ]);
    }

    function test_lighting_cancel_discards_all_channels() {
        openLighting("mute_sync");
        const button = findChild(popup, "edit-color-unmuted");
        verify(button && button.visible);
        verify(findChild(popup, "edit-color-muted").visible);
        verify(!findChild(popup, "edit-color-mic"));
        mouseClick(button);
        const picker = findChild(popup, "card-color-picker");
        tryVerify(() => picker.opened && picker.initialized);
        for (const key of ["r", "g", "b"]) {
            const channel = findChild(picker.contentItem, "color-channel-" + key);
            channel.forceActiveFocus();
            keyClick(Qt.Key_Right);
        }
        compare(picker.pickedHex, "#0b0c0d");
        mouseClick(findChild(picker, "color-picker-cancel"));
        tryVerify(() => !picker.opened);
        compare(controlSpy.count, 0);
        mouseClick(button);
        tryVerify(() => picker.opened && picker.initialized);
        compare(picker.pickedHex, "#0a0b0c");
        mouseClick(findChild(picker, "color-picker-cancel"));
        tryVerify(() => !picker.opened);
    }

    function test_apply_restores_selected_mode_after_editing_another_slot() {
        openLighting("mute_sync");
        mouseClick(findChild(popup, "edit-color-unmuted"));
        const picker = findChild(popup, "card-color-picker");
        tryVerify(() => picker.opened && picker.initialized);
        mouseClick(findChild(picker, "color-slot-mic"));
        picker.setChannel(0, 100);
        mouseClick(findChild(picker, "color-slot-unmuted"));
        mouseClick(findChild(picker, "color-picker-apply"));
        tryVerify(() => !picker.opened);
        compare(controlSpy.signalArguments.map(args => [args[1], args[2]]),
            [["mic_r", 100], ["link_mode", "mute_sync"]]);
    }

    function test_lighting_keeps_driver_labels_and_group_order() {
        openLighting("mute_sync");
        const section = findChild(popup, "section-view");
        verify(section !== null);
        compare(section.groups.map(group => group.id),
            ["link-mode", "link-mute-sync", "link-unmuted", "link-muted", "link-effect"]);
        const mode = section.groups[0].controls.find(control => control.id === "link_mode");
        compare(mode.hint, "driver mode hint");
        compare(mode.options.find(option => option.value === "mic_color").label, "Driver fixed");
        compare(mode.options.find(option => option.value === "manual").label, "Driver custom");
        compare(section.groups.find(group => group.id === "link-unmuted").title, "Driver unmuted");
    }

    function test_lighting_hex_entry_updates_active_slot() {
        openLighting("mic_color");
        mouseClick(findChild(popup, "edit-color-mic"));
        const picker = findChild(popup, "card-color-picker");
        tryVerify(() => picker.opened && picker.initialized);
        const hex = findChild(picker.contentItem, "color-picker-hex-input");
        verify(hex !== null);
        compare(hex.text, "#0A0B0C");
        hex.text = "#12AB34";
        hex.accepted();
        compare(picker.slotColors.mic, "#12ab34");
        compare(picker.pickedHex, "#12ab34");
        compare(hex.text, "#12AB34");
        hex.text = "not-a-color";
        hex.accepted();
        compare(picker.slotColors.mic, "#12ab34");
        compare(hex.text, "#12AB34");
        controlSpy.clear();
        mouseClick(findChild(picker, "color-picker-apply"));
        tryVerify(() => !picker.opened);
        compare(controlSpy.signalArguments.map(args => [args[1], args[2]]),
            [["mic_r", 18], ["mic_g", 171], ["mic_b", 52]]);
    }

    function test_mic_without_boom_renders_full_width_alone() {
        const micSnap = makeMicrophoneSnapshot();
        popup.overviews = [makeHeadsetSnapshot(), micSnap];
        waitForRendering(popup);
        const micCard = findChild(popup, "input-device-card");
        verify(micCard && micCard.visible);
        verify(!findChild(micCard, "card-light-toggle-button").visible);
        verify(!findChild(micCard, "card-color-wheel-button").visible);
        compare(findChild(micCard, "subtitle-plain").text, micSnap.subtitle);
        compare(micCard.width, findChild(popup, "output-device-card").width);
    }

    function test_widths_and_themes_render_without_overlap() {
        for (const w of [340, 392, 540]) {
            popup.popupWidth = w;
            popup.width = w;
            Kirigami.Theme.colorSet = Kirigami.Theme.Window;
            waitForRendering(popup);
            compare(popup.implicitWidth, w);
            compare(popup.header.implicitWidth, w);
            verify(popup.header.implicitHeight > 0);
            Kirigami.Theme.colorSet = Kirigami.Theme.View;
            waitForRendering(popup);
        }
    }

    function test_tray_tooltip_hierarchy_deduplication_and_toggle() {
        const comp = Qt.createComponent("../contents/ui/TrayTooltip.qml");
        compare(comp.status, Component.Ready, comp.errorString());
        const tip = comp.createObject(this, {
            sound: popup.mixer,
            snapshot: makeHeadsetSnapshot({
                metrics: [
                    { id: "left", kind: "battery", shortLabel: "Л", label: "Левый", valueText: "92%", percent: 92, state: "normal" },
                    { id: "right", kind: "battery", shortLabel: "П", label: "Правый", valueText: "88%", percent: 88, state: "charging", charging: true },
                    { id: "case", kind: "battery", shortLabel: "Кейс", label: "Кейс", valueText: "64%", percent: 64, state: "cached" },
                    { id: "absent", kind: "battery", shortLabel: "X", label: "X", valueText: "—", state: "unavailable" }
                ]
            }),
            showDevice: true,
            wheelChangesMicWithShift: true,
            middleClickAction: 0
        });
        verify(tip !== null);
        waitForRendering(tip);

        compare(tip.visibleMetrics.length, 3);
        verify(findChild(tip, "tooltip-device-section").visible);
        verify(findChild(tip, "tooltip-metrics-row").visible);
        verify(findChild(tip, "tooltip-device-subtitle").visible);
        verify(findChild(tip, "tooltip-charging-right").visible);
        verify(!findChild(tip, "tooltip-charging-left").visible);
        verify(tip.implicitWidth >= tip.minCardWidth && tip.implicitWidth <= tip.maxCardWidth);

        verify(tip.showDeviceHeading);
        verify(findChild(tip, "tooltip-device-heading").visible);

        tip.showDevice = false;
        waitForRendering(tip);
        verify(!tip.hasDeviceSection);
        verify(!findChild(tip, "tooltip-device-section").visible);

        tip.destroy();
    }
}
