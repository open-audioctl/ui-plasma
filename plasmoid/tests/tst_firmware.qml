import QtQuick
import QtTest
import "../contents/ui"
import "../contents/ui/ReconnectState.js" as ReconnectState

Item {
    width: 440
    height: 540

    Sound { id: mixer }

    DevicePopup {
        id: popup
        width: 432
        height: 500
        mixer: mixer
    }

    DeviceClient {
        id: client
        autoRefreshOnConnect: false
    }

    Component {
        id: inactiveClientComponent

        DeviceClient {
            property var calls: []

            function callManagerMethod(member, args) {
                calls = calls.concat([{ member: member, args: args }]);
                return { isFinished: true, isError: false };
            }

            function callDeviceMethod(path, member, payload) {
                calls = calls.concat([{ path: path, member: member, payload: payload }]);
                return { isFinished: true, isError: false, value: "{}" };
            }
        }
    }

    TestCase {
        id: tc
        name: "UpdatesOperationsAndReconnect"
        when: windowShown

        SignalSpy {
            id: actionSpy
            target: popup
            signalName: "actionInvokeRequested"
        }

        SignalSpy {
            id: controlSpy
            target: popup
            signalName: "controlChangeRequested"
        }

        function test_network_proxy_trims_and_clears() {
            const deviceClient = createTemporaryObject(inactiveClientComponent, tc);
            verify(deviceClient !== null);
            deviceClient.setNetworkProxy("  socks5h://127.0.0.1:1080  ");
            deviceClient.setNetworkProxy("  ");
            compare(deviceClient.calls, [
                { member: "SetProxy", args: ["socks5h://127.0.0.1:1080"] },
                { member: "SetProxy", args: [""] }
            ]);
        }

        function makeDeviceWithUpdateSection() {
            return {
                schemaVersion: "1.0",
                locale: "ru_RU",
                device: {
                    id: "dev-earbuds-1",
                    driverId: "example",
                    kind: "earbuds",
                    vendor: "AudioWorks",
                    model: "Buds Pro",
                    displayName: "AudioWorks Buds Pro",
                    address: "11:22:33:44:55:66",
                    visual: { themeIcon: "audio-headphones" }
                },
                connected: true,
                writable: true,
                metrics: [],
                quickControls: [],
                notices: [
                    {
                        id: "fw-avail",
                        severity: "positive",
                        category: "update_available",
                        text: "Доступно обновление ПО 1.6.0",
                        actions: [
                            { sectionId: "updates", label: "Обновить…" }
                        ]
                    }
                ],
                sections: [
                    {
                        id: "updates",
                        title: "Обновления и язык",
                        subtitle: "Доступна версия 1.6.0",
                        icon: "system-software-update",
                        badge: true,
                        refreshActionId: "check_updates"
                    }
                ]
            };
        }

        function makeUpdatesSectionSnapshot(progressControl) {
            const groups = [];
            if (progressControl) {
                groups.push({
                    id: "active_progress",
                    controls: [progressControl]
                });
            }
            groups.push(
                {
                    id: "firmware_group",
                    title: "Прошивка устройства",
                    controls: [
                        {
                            id: "fw_version",
                            kind: "text",
                            label: "Текущая версия",
                            writable: false,
                            value: "1.4.6 → 1.6.0",
                            monospace: true,
                            url: "https://example.org/changelog/1.6.0"
                        },
                        {
                            id: "install_firmware",
                            kind: "action",
                            label: "Обновление прошивки",
                            writable: true,
                            buttonLabel: "Установить прошивку",
                            icon: "system-software-update",
                            emphasis: "primary",
                            options: [
                                {
                                    value: "auto",
                                    label: "Наушники + USB-адаптер",
                                    hint: "Обновляет оба наушника и приёмник",
                                    confirm: {
                                        severity: "warning",
                                        text: "Начать обновление наушников и адаптера?",
                                        confirmLabel: "Установить",
                                        cancelLabel: "Отмена"
                                    }
                                },
                                {
                                    value: "case",
                                    label: "Зарядный кейс (USB)",
                                    hint: "Требуется подключение кейса по кабелю",
                                    confirm: {
                                        severity: "warning",
                                        text: "Обновить зарядный кейс по USB?",
                                        confirmLabel: "Обновить кейс",
                                        cancelLabel: "Отмена"
                                    }
                                }
                            ]
                        }
                    ]
                },
                {
                    id: "voice_pack_group",
                    title: "Язык голосовых подсказок",
                    controls: [
                        {
                            id: "install_voice_pack",
                            kind: "action",
                            label: "Голосовой пакет",
                            writable: true,
                            buttonLabel: "Установить язык",
                            icon: "preferences-desktop-locale",
                            emphasis: "normal",
                            options: [
                                {
                                    value: "ru",
                                    label: "Русский (RU)",
                                    hint: "450 КБ",
                                    confirm: {
                                        severity: "warning",
                                        text: "Установить русский голосовой пакет?",
                                        confirmLabel: "Установить язык",
                                        cancelLabel: "Отмена"
                                    }
                                },
                                {
                                    value: "en",
                                    label: "English (EN)",
                                    hint: "440 КБ",
                                    confirm: {
                                        severity: "warning",
                                        text: "Install English voice pack?",
                                        confirmLabel: "Install",
                                        cancelLabel: "Cancel"
                                    }
                                }
                            ]
                        }
                    ]
                }
            );
            return {
                schemaVersion: "1.0",
                locale: "ru_RU",
                deviceId: "dev-earbuds-1",
                sectionId: "updates",
                notices: [
                    {
                        id: "fw-summary",
                        severity: "positive",
                        text: "Доступно обновление прошивки до 1.6.0",
                        actions: []
                    }
                ],
                groups: groups
            };
        }

        function init() {
            actionSpy.clear();
            controlSpy.clear();
            popup.reset();
            popup.overviews = [makeDeviceWithUpdateSection()];
            popup.sectionSnapshot = null;
            popup.showFirmwareBanner = true;
            popup.confirmDisruptiveChanges = true;
            waitForRendering(popup);
        }

        function test_inactive_reconnect_closes_session_after_grace() {
            const path = "/io/github/open_audioctl/devices/d1";
            const client = createTemporaryObject(inactiveClientComponent, tc, {
                deviceIdToPath: { headset: path }
            });
            verify(client);
            compare(client.active, false);

            client.setControl("headset", "mode", "ambient", true, true);
            compare(client.calls.length, 1);
            compare(client.calls[0].member, "SetControl");
            compare(client.calls[0].path, path);

            const grace = findChild(client, "reconnectGrace");
            verify(grace && grace.running);
            grace.stop();
            grace.triggered();
            compare(client.reconnectingDeviceId, "");
            compare(client.calls.length, 2);
            compare(client.calls[1].member, "CloseSession");
            compare(client.calls[1].path, path);
        }

        function test_separate_firmware_and_voice_pack_actions_with_local_selection() {
            popup.sectionSnapshot = makeUpdatesSectionSnapshot(null);
            popup.openSectionFor("dev-earbuds-1", "updates", false);
            waitForRendering(popup);

            // Separate groups rendered in emitted order
            verify(findChild(popup, "control-group-firmware_group") !== null);
            verify(findChild(popup, "control-group-voice_pack_group") !== null);

            // Select "case" in firmware group and confirm
            const fwCtrl = findChild(popup, "control-install_firmware");
            const fwCombo = findChild(fwCtrl, "actionOptionCombo");
            const fwBtn = findChild(fwCtrl, "actionMultiButton");
            verify(fwCombo !== null && fwBtn !== null);
            fwCombo.activated(1);
            mouseClick(fwBtn);
            tryVerify(function () { return popup.pendingConfirm !== null; });
            compare(popup.pendingConfirm.text, "Обновить зарядный кейс по USB?");
            compare(actionSpy.count, 0);

            findChild(popup, "confirm-accept-action").trigger();
            compare(actionSpy.count, 1);
            compare(actionSpy.signalArguments[0][0], "dev-earbuds-1");
            compare(actionSpy.signalArguments[0][1], "install_firmware");
            compare(actionSpy.signalArguments[0][2].option, "case");
            compare(actionSpy.signalArguments[0][3], true);

            // Independently select "en" in voice pack group -> emits install_voice_pack, NOT install_firmware
            actionSpy.clear();
            const vpCtrl = findChild(popup, "control-install_voice_pack");
            const vpCombo = findChild(vpCtrl, "actionOptionCombo");
            const vpBtn = findChild(vpCtrl, "actionMultiButton");
            verify(vpCombo !== null && vpBtn !== null);
            vpCombo.activated(1);
            mouseClick(vpBtn);
            tryVerify(function () { return popup.pendingConfirm !== null; });
            compare(popup.pendingConfirm.text, "Install English voice pack?");

            findChild(popup, "confirm-accept-action").trigger();
            compare(actionSpy.count, 1);
            compare(actionSpy.signalArguments[0][1], "install_voice_pack");
            compare(actionSpy.signalArguments[0][2].option, "en");
            compare(actionSpy.signalArguments[0][3], true);
        }

        function test_progress_cancel_and_persistence_across_close_reopen() {
            const runningProg = {
                id: "update_progress",
                kind: "progress",
                label: "Обновление",
                writable: false,
                state: "running",
                stageTitle: "Этап 1 из 3 · Левый наушник",
                stepText: "Передача прошивки…",
                percent: 42,
                detail: "120 / 280 стр.",
                cancellable: true,
                cancelActionId: "cancel_update",
                cancelLabel: "Отменить"
            };
            popup.sectionSnapshot = makeUpdatesSectionSnapshot(runningProg);
            popup.openSectionFor("dev-earbuds-1", "updates", true);
            waitForRendering(popup);

            const progCtrl = findChild(popup, "control-update_progress");
            const stageLbl = findChild(progCtrl, "progressStageLabel");
            const cancelBtn = findChild(progCtrl, "progressCancelButton");
            compare(stageLbl.text, "Этап 1 из 3 · Левый наушник");
            verify(cancelBtn.visible);

            // Clicking cancel invokes cancelActionId directly
            mouseClick(cancelBtn);
            compare(actionSpy.count, 1);
            compare(actionSpy.signalArguments[0][1], "cancel_update");

            // Non-cancellable stage hides cancel button
            const commitProg = {
                id: "update_progress",
                kind: "progress",
                label: "Обновление",
                writable: false,
                state: "running",
                stageTitle: "Этап 3 из 3",
                stepText: "Применение прошивки…",
                percent: 96,
                cancellable: false
            };
            popup.sectionSnapshot = makeUpdatesSectionSnapshot(commitProg);
            waitForRendering(popup);
            verify(!findChild(popup, "control-update_progress").children.length || !findChild(findChild(popup, "control-update_progress"), "progressCancelButton").visible);

            // Closing and reopening section preserves live progress snapshot
            popup.reset();
            popup.openSectionFor("dev-earbuds-1", "updates", false);
            waitForRendering(popup);
            const reopenedStage = findChild(findChild(popup, "control-update_progress"), "progressStageLabel");
            compare(reopenedStage.text, "Этап 3 из 3");
        }

        function test_new_device_during_update_keeps_cancel_on_original_device() {
            const device = makeDeviceWithUpdateSection();
            const other = makeDeviceWithUpdateSection();
            other.device.id = "dev-earbuds-2";
            popup.sectionSnapshot = makeUpdatesSectionSnapshot({
                id: "update_progress", kind: "progress", label: "Update", state: "running",
                percent: 42, stageTitle: "Sending firmware", cancellable: true,
                cancelActionId: "cancel_update", cancelLabel: "Cancel"
            });
            popup.openSectionFor(device.device.id, "updates", true);
            popup.overviews = [other, device];
            waitForRendering(popup);
            verify(!findChild(popup, "sound-card").visible);
            compare(findChild(popup, "progressStageLabel").text, "Sending firmware");
            mouseClick(findChild(popup, "progressCancelButton"));
            compare(actionSpy.count, 1);
            compare(actionSpy.signalArguments[0][0], device.device.id);
            compare(actionSpy.signalArguments[0][1], "cancel_update");
        }

        function test_reconnect_state_policy_and_optional_reconnect_warning() {
            const devId = "dev-earbuds-1";
            verify(!ReconnectState.isPopupBusy(false, devId, false));
            verify(!ReconnectState.shouldSuppressErrorBanner(false, devId, false));
            // Ordinary write error MUST NOT be swallowed before drop
            verify(!ReconnectState.shouldSwallowWriteError(devId, devId, false, false));
            // expectsReconnect write error IS tolerated
            verify(ReconnectState.shouldSwallowWriteError(devId, devId, true, false));
            verify(!ReconnectState.shouldRestartPostAckGrace(devId, devId, false, false));
            verify(ReconnectState.shouldRestartPostAckGrace(devId, devId, true, false));

            // Once drop is observed, busy & banner suppression engage together
            verify(ReconnectState.isPopupBusy(false, devId, true));
            verify(ReconnectState.shouldSuppressErrorBanner(false, devId, true));
            verify(ReconnectState.shouldSwallowWriteError(devId, devId, false, true));
            verify(!ReconnectState.shouldRestartPostAckGrace(devId, devId, true, true));

            // Optional local reconnect warning respects confirmDisruptiveChanges
            popup.confirmDisruptiveChanges = true;
            popup.requestControlWrite(devId, "multipoint", true, null, true);
            verify(popup.pendingConfirm !== null);
            compare(controlSpy.count, 0);
            popup.pendingConfirm = null;

            popup.confirmDisruptiveChanges = false;
            popup.requestControlWrite(devId, "multipoint", true, null, true);
            compare(popup.pendingConfirm, null);
            compare(controlSpy.count, 1);
            compare(controlSpy.signalArguments[0][1], "multipoint");
            compare(controlSpy.signalArguments[0][3], false);
            compare(controlSpy.signalArguments[0][4], true);
        }

        function test_device_client_snapshot_and_base64_helpers() {
            const b64 = client.assets.bytesToBase64([72, 105, 33]);
            compare(b64, "SGkh");

            const devSnap = makeDeviceWithUpdateSection();
            client.devicePaths = ["/io/github/open_audioctl/devices/d01"];
            client.applySnapshot(devSnap, "/io/github/open_audioctl/devices/d01");
            compare(client.overviews.length, 1);
            compare(client.overviews[0].device.id, "dev-earbuds-1");

            const secSnap = makeUpdatesSectionSnapshot({
                id: "op",
                kind: "progress",
                label: "Op",
                writable: false,
                state: "running",
                stepText: "Working",
                percent: 50,
                cancellable: false
            });
            client.activeSectionDeviceId = "dev-earbuds-1";
            client.activeSectionId = "updates";
            client.applySnapshot(secSnap, "/io/github/open_audioctl/devices/d01");
            verify(client.activeSectionSnapshot !== null);
            compare(client.activeSectionSnapshot.sectionId, "updates");
            compare(client.operationActiveIds["dev-earbuds-1"], true);
        }

        function test_device_client_active_gating_and_transient_asset_errors() {
            client.clearAllDeviceState();
            client.active = false;

            // Updating devicePaths while inactive MUST NOT open hardware sessions
            client.handleDevicePathsUpdated(["/io/github/open_audioctl/devices/d02"]);
            compare(client.devicePaths.length, 1);
            compare(Object.keys(client.openedSessionPaths).length, 0);
            compare(Object.keys(client.pendingOverviewPaths).length, 0);

            // Schedule while inactive is ignored
            client.scheduleOverviewFetch("/io/github/open_audioctl/devices/d02");
            compare(Object.keys(client.pendingOverviewPaths).length, 0);

            // Late complete() from an old generation MUST be ignored without mutating maps
            const staleGen = client.assets.generation;
            client.assets.clear();
            verify(client.assets.generation > staleGen);
            client.assets.complete("vendor/stale", ["image/png", [72, 105, 33]], staleGen);
            compare(client.assets.cache["vendor/stale"], undefined);
            compare(client.assets.failedInSession["vendor/stale"], undefined);

            // Valid complete() populates data URL cache
            const currentGen = client.assets.generation;
            client.assets.complete("vendor/live", ["image/png", [72, 105, 33]], currentGen);
            compare(client.assets.cache["vendor/live"], "data:image/png;base64,SGkh");

            // Transient GetAsset error MUST NOT permanently store "" in assets.cache
            client.assets.handleAssetError("vendor/model-1", "org.freedesktop.DBus.Error.NoReply", currentGen);
            compare(client.assets.cache["vendor/model-1"], undefined);
            compare(client.assets.failedInSession["vendor/model-1"], true);

            // Suppressed within the same session, then retried after reopen
            let requestedIds = [];
            const onReq = function (aid) { requestedIds.push(aid); };
            client.assets.requested.connect(onReq);
            try {
                client.assets.ensure("vendor/model-1");
                compare(requestedIds, []);

                client.active = true;
                compare(client.assets.failedInSession["vendor/model-1"], undefined);
                client.assets.ensure("vendor/model-1");
                compare(requestedIds, ["vendor/model-1"]);
                client.active = false;

                // Permanent INVALID_ARGS caches "" across reopen until assets.clear() bumps generation
                requestedIds = [];
                client.assets.handleAssetError("vendor/missing", "io.github.open_audioctl.Error.INVALID_ARGS", client.assets.generation);
                compare(client.assets.cache["vendor/missing"], "");
                client.assets.beginSession();
                client.assets.ensure("vendor/missing");
                compare(requestedIds, []);

                client.assets.clear();
                compare(client.assets.cache["vendor/missing"], undefined);
                client.assets.ensure("vendor/missing");
                compare(requestedIds, ["vendor/missing"]);
            } finally {
                client.assets.requested.disconnect(onReq);
            }
        }
    }
}
