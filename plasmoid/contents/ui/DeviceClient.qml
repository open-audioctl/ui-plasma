pragma ComponentBehavior: Bound

import QtQuick
import "I18n.js" as I18n
import "ListUtil.js" as ListUtil
import "ReconnectState.js" as ReconnectState

Item {
    id: client

    readonly property ShellTranslations translations: ShellTranslations {}
    readonly property string serviceName: bus.serviceName
    readonly property string managerPath: bus.managerPath
    readonly property string managerInterface: bus.managerInterface
    readonly property string deviceInterface: bus.deviceInterface

    property bool active: false
    property bool autoRefreshOnConnect: true
    property string locale: I18n.sessionLocaleTag()
    property string activeSectionDeviceId: ""
    property string activeSectionId: ""

    readonly property alias audioBus: bus
    readonly property bool serviceRegistered: bus.registered
    property bool loading: false
    property bool busy: false
    // Queue of user control writes serialized while a SetControl RPC is in flight.
    // Same-control repeats coalesce (sliders); distinct controls (e.g. R/G/B) never drop.
    property var pendingControlWrites: []

    onBusyChanged: {
        if (!busy) {
            Qt.callLater(flushNextControlWrite);
        }
    }
    property string serviceError: ""
    property var deviceError: null
    readonly property string errorText: serviceError || (deviceError?.message ?? "")
    property int requestGeneration: 0
    property var managerRequest: null
    property bool managerDirty: false
    property string installedDrivers: ""

    // Ordered list of Device1 object paths from Manager1.DevicePaths
    property var devicePaths: []
    // Map of objectPath -> deviceId
    property var pathToDeviceId: ({})
    // Map of deviceId -> objectPath
    property var deviceIdToPath: ({})
    // Map of deviceId -> DeviceSnapshot
    property var overviewsById: ({})
    // Ordered list of DeviceSnapshot for popup consumption
    property var overviews: []
    // Map of deviceId -> { sectionId -> SectionSnapshot }
    property var sectionsByDevice: ({})
    // Current active SectionSnapshot
    readonly property var activeSectionSnapshot: {
        if (!activeSectionDeviceId || !activeSectionId) {
            return null;
        }
        const devMap = sectionsByDevice[activeSectionDeviceId];
        return (devMap && devMap[activeSectionId]) ? devMap[activeSectionId] : null;
    }

    readonly property DeviceAssets assets: DeviceAssets {
        onRequested: function (assetId, drvGen) {
            const reply = client.callManagerMethod("GetAsset", [assetId]);
            client.handlePendingReply(reply, function (_val, values) {
                // Plasma decodes ay as a QList of DBus.byte value types.
                const bytes = values[1];
                const data = bytes && bytes.length && bytes[0].value !== undefined
                    ? Array.from(bytes, item => item.value) : bytes;
                client.assets.complete(assetId, [String(values[0]), data], drvGen);
            }, function (_msg, errName) {
                client.assets.handleAssetError(assetId, errName, drvGen);
            });
        }
    }

    // Coalesced per-device overview invalidations and opened hardware sessions
    property var pendingOverviewPaths: ({})
    property var openedSessionPaths: ({})

    // Tracks one-shot refreshActionId invocation per device appearance
    property var refreshedOnConnect: ({})

    // Reconnect state for writes with expectsReconnect: true
    property string reconnectingDeviceId: ""
    property bool reconnectingSawDrop: false
    readonly property bool reconnectTimerRunning: reconnectBannerDelay.running

    // Map of deviceId -> true when an operation/progress is running on that device
    readonly property var operationActiveIds: ListUtil.operationActiveIds(overviews, sectionsByDevice)

    signal metricsReply(var token, var metrics)
    signal metricsSkipped(var token)
    signal recommendationsChanged()

    visible: false
    width: 0
    height: 0

    function tr(enText, ruText) {
        return translations.tr(enText, ruText);
    }

    function rebuildOverviewsArray() {
        const list = [];
        for (let i = 0; i < devicePaths.length; ++i) {
            const path = devicePaths[i];
            const devId = pathToDeviceId[path];
            if (devId && overviewsById[devId]) {
                list.push(overviewsById[devId]);
            }
        }
        overviews = list;
    }

    function bumpGeneration() {
        requestGeneration += 1;
        managerRequest = null;
        managerDirty = false;
        loading = false;
    }

    function cancelPendingOverviewFetches() {
        overviewDebounceTimer.stop();
        pendingOverviewPaths = ({});
    }

    function markSessionOpened(objectPath) {
        const path = String(objectPath || "");
        if (openedSessionPaths[path]) {
            return openedSessionPaths[path];
        }
        const next = Object.assign({}, openedSessionPaths);
        const session = {path: path};
        next[path] = session;
        openedSessionPaths = next;
        return session;
    }

    function clearErrors() {
        serviceError = "";
        deviceError = null;
    }

    function reportDeviceError(session, name, message) {
        if (openedSessionPaths[session.path] !== session) {
            return false;
        }
        if (name === "io.github.open_audioctl.Error.UNKNOWN_DEVICE" || name === "org.freedesktop.DBus.Error.UnknownObject") {
            if (deviceError?.session === session) {
                deviceError = null;
            }
            fetchManagerDevicePaths();
            return false;
        }
        deviceError = {session: session, message: message};
        return true;
    }

    onOpenedSessionPathsChanged: {
        if (deviceError && openedSessionPaths[deviceError.session.path] !== deviceError.session) {
            deviceError = null;
        }
    }

    function scheduleOverviewFetch(objectPath) {
        const path = String(objectPath || "");
        if (!active || path.length === 0 || !serviceRegistered) {
            return;
        }
        if (!pendingOverviewPaths[path]) {
            const next = Object.assign({}, pendingOverviewPaths);
            next[path] = true;
            pendingOverviewPaths = next;
        }
        overviewDebounceTimer.restart();
    }

    function flushPendingOverviewFetches() {
        const paths = Object.keys(pendingOverviewPaths || ({}));
        pendingOverviewPaths = ({});
        if (!active || !serviceRegistered || paths.length === 0) {
            return;
        }
        for (let i = 0; i < paths.length; ++i) {
            fetchOverviewByPath(paths[i]);
        }
    }

    function clearAllDeviceState() {
        bumpGeneration();
        cancelPendingOverviewFetches();
        assets.clear();
        installedDrivers = "";
        devicePaths = [];
        pathToDeviceId = ({});
        deviceIdToPath = ({});
        overviewsById = ({});
        overviews = [];
        sectionsByDevice = ({});
        refreshedOnConnect = ({});
        openedSessionPaths = ({});
        loading = false;
        pendingControlWrites = [];
        busy = false;
    }

    function handleDevicePathsUpdated(rawPaths) {
        const nextPaths = ListUtil.normalizePathList(rawPaths);
        const nextSet = {};
        for (let i = 0; i < nextPaths.length; ++i) {
            nextSet[nextPaths[i]] = true;
        }

        // Handle expected reconnect drop tracking
        if (reconnectingDeviceId.length > 0) {
            const trackedPath = deviceIdToPath[reconnectingDeviceId] || "";
            const stillPresent = trackedPath.length > 0 && Boolean(nextSet[trackedPath]);
            if (!stillPresent) {
                reconnectingSawDrop = true;
                reconnectGrace.interval = 8000;
                reconnectGrace.restart();
            } else if (reconnectingSawDrop) {
                reconnectingDeviceId = "";
                reconnectingSawDrop = false;
                reconnectGrace.stop();
                if (!active) {
                    closeAllOpenedSessions();
                }
            }
        }

        // Remove state for departed devices
        const prevPaths = devicePaths;
        const p2id = Object.assign({}, pathToDeviceId);
        const id2p = Object.assign({}, deviceIdToPath);
        const ovCopy = Object.assign({}, overviewsById);
        const secCopy = Object.assign({}, sectionsByDevice);
        const refCopy = Object.assign({}, refreshedOnConnect);
        const openCopy = Object.assign({}, openedSessionPaths);
        const pendCopy = Object.assign({}, pendingOverviewPaths);

        for (let i = 0; i < prevPaths.length; ++i) {
            const oldPath = prevPaths[i];
            if (!nextSet[oldPath]) {
                const oldId = p2id[oldPath];
                delete p2id[oldPath];
                if (openCopy[oldPath]) {
                    callDeviceMethod(oldPath, "CloseSession", []);
                    delete openCopy[oldPath];
                }
                delete pendCopy[oldPath];
                pendingControlWrites = pendingControlWrites.filter(e => e.path !== oldPath);
                if (oldId) {
                    delete id2p[oldId];
                    delete ovCopy[oldId];
                    delete secCopy[oldId];
                    const refKeys = Object.keys(refCopy);
                    for (let r = 0; r < refKeys.length; ++r) {
                        if (refKeys[r].startsWith(oldId + ":")) {
                            delete refCopy[refKeys[r]];
                        }
                    }
                }
            }
        }

        pathToDeviceId = p2id;
        deviceIdToPath = id2p;
        overviewsById = ovCopy;
        sectionsByDevice = secCopy;
        refreshedOnConnect = refCopy;
        openedSessionPaths = openCopy;
        pendingOverviewPaths = pendCopy;
        devicePaths = nextPaths;
        rebuildOverviewsArray();

        if (active) {
            for (let i = 0; i < nextPaths.length; ++i) {
                fetchOverviewByPath(nextPaths[i]);
            }
        }
    }

    function callManagerMethod(member, args) {
        return bus.call(bus.managerPath, bus.managerInterface, member, args);
    }

    function callDeviceMethod(path, member, payload) {
        return bus.call(path, bus.deviceInterface, member, payload);
    }

    function setNetworkProxy(proxyUrl) {
        const reply = callManagerMethod("SetProxy", [String(proxyUrl || "").trim()]);
        if (reply) {
            handlePendingReply(reply, function () {}, function () {
                serviceError = tr("Could not apply the update proxy.", "Не удалось применить прокси для обновлений.");
            });
        }
    }

    function refreshDevices(callDaemonRefresh) {
        if (!active || !serviceRegistered) {
            loading = false;
            return;
        }
        loading = true;
        clearErrors();
        const gen = requestGeneration;
        if (callDaemonRefresh) {
            const reply = callManagerMethod("Refresh", []);
            handlePendingReply(reply, function () {
                if (ReconnectState.isStaleGeneration(gen, requestGeneration)) {
                    return;
                }
                fetchManagerDevicePaths();
            }, function (msg) {
                if (ReconnectState.isStaleGeneration(gen, requestGeneration)) {
                    return;
                }
                loading = false;
                serviceError = msg;
            });
        } else {
            fetchManagerDevicePaths();
        }
    }

    function fetchManagerDevicePaths() {
        if (!active || !serviceRegistered) {
            return;
        }
        if (managerRequest) {
            managerDirty = true;
            return;
        }
        const reply = bus.getAll(managerPath, managerInterface);
        managerRequest = reply;
        function complete() {
            if (reply !== managerRequest) {
                return false;
            }
            managerRequest = null;
            if (managerDirty) {
                managerDirty = false;
                fetchManagerDevicePaths();
                return false;
            }
            return true;
        }
        handlePendingReply(reply, function (props) {
            if (!complete()) {
                return;
            }
            const forced = loading;
            loading = false;
            const drivers = ListUtil.toList(props.InstalledDrivers).map(String).join(":");
            const changed = installedDrivers !== drivers;
            installedDrivers = drivers;
            if (changed) {
                assets.clear();
            }
            const paths = ListUtil.normalizePathList(props.DevicePaths);
            if (forced || changed || paths.length !== devicePaths.length || paths.some((path, i) => path !== devicePaths[i])) {
                handleDevicePathsUpdated(paths);
            }
        }, function (msg) {
            if (complete() && loading) {
                loading = false;
                serviceError = msg;
            }
        });
    }

    function applySnapshot(snap, objectPath) {
        if (!snap || typeof snap !== "object" || (objectPath && devicePaths.indexOf(objectPath) < 0)) {
            return;
        }
        // DeviceSnapshot has `device` and `quickControls`
        if (snap.device && snap.device.id) {
            const devId = String(snap.device.id);
            if (objectPath) {
                const p2id = Object.assign({}, pathToDeviceId);
                p2id[objectPath] = devId;
                pathToDeviceId = p2id;
                const id2p = Object.assign({}, deviceIdToPath);
                id2p[devId] = objectPath;
                deviceIdToPath = id2p;
            }
            const ovCopy = Object.assign({}, overviewsById);
            ovCopy[devId] = snap;
            overviewsById = ovCopy;
            rebuildOverviewsArray();

            if (snap.device.visual && snap.device.visual.assetId) {
                assets.ensure(snap.device.visual.assetId);
            }
            maybeRunConnectRefreshActions(snap);
            return;
        }
        // SectionSnapshot has `deviceId` and `sectionId`
        if (snap.deviceId && snap.sectionId) {
            const devId = String(snap.deviceId);
            const secId = String(snap.sectionId);
            const allSecs = Object.assign({}, sectionsByDevice);
            const devSecs = Object.assign({}, allSecs[devId] || ({}));
            devSecs[secId] = snap;
            allSecs[devId] = devSecs;
            sectionsByDevice = allSecs;
        }
    }

    function maybeRunConnectRefreshActions(deviceSnapshot) {
        if (!active || !autoRefreshOnConnect || !deviceSnapshot || !deviceSnapshot.device || !deviceSnapshot.device.id) {
            return;
        }
        const devId = String(deviceSnapshot.device.id);
        const sections = ListUtil.toList(deviceSnapshot.sections);
        const refCopy = Object.assign({}, refreshedOnConnect);
        let changed = false;
        for (let i = 0; i < sections.length; ++i) {
            const sec = sections[i];
            if (sec && sec.id && sec.refreshActionId) {
                const key = devId + ":" + String(sec.id);
                if (!refCopy[key]) {
                    refCopy[key] = true;
                    changed = true;
                    invokeAction(devId, String(sec.refreshActionId), {}, false, false, true);
                }
            }
        }
        if (changed) {
            refreshedOnConnect = refCopy;
        }
    }

    function fetchOverviewByPath(objectPath) {
        if (!active || !objectPath || !serviceRegistered || devicePaths.indexOf(objectPath) < 0) {
            return;
        }
        if (pendingOverviewPaths[objectPath]) {
            const nextPend = Object.assign({}, pendingOverviewPaths);
            delete nextPend[objectPath];
            pendingOverviewPaths = nextPend;
        }
        const session = markSessionOpened(objectPath);
        const gen = requestGeneration;
        const reply = callDeviceMethod(objectPath, "GetOverview", [locale]);
        handlePendingReply(reply, function (val) {
            if (ReconnectState.isStaleGeneration(gen, requestGeneration) || openedSessionPaths[objectPath] !== session) {
                return;
            }
            try {
                const snap = JSON.parse(String(val));
                applySnapshot(snap, objectPath);
                if (snap && snap.device && String(snap.device.id) === activeSectionDeviceId && activeSectionId.length > 0) {
                    fetchSection(activeSectionDeviceId, activeSectionId);
                }
            } catch (err) {
                serviceError = tr("Invalid device snapshot: ", "Некорректный снимок устройства: ") + err;
            }
        }, function (msg, errName) {
            if (ReconnectState.isStaleGeneration(gen, requestGeneration)) {
                return;
            }
            reportDeviceError(session, errName, msg);
        });
    }

    function fetchOverview(deviceId) {
        const path = deviceIdToPath[String(deviceId || "")];
        if (path) {
            fetchOverviewByPath(path);
        }
    }

    function fetchSection(deviceId, sectionId) {
        const devId = String(deviceId || "");
        const secId = String(sectionId || "");
        // A newly opened section must not initialize editors from a previous visit.
        if (secId && (activeSectionDeviceId !== devId || activeSectionId !== secId) && sectionsByDevice[devId]?.[secId]) {
            const deviceSections = Object.assign({}, sectionsByDevice[devId]);
            delete deviceSections[secId];
            sectionsByDevice = Object.assign({}, sectionsByDevice, { [devId]: deviceSections });
        }
        activeSectionDeviceId = devId;
        activeSectionId = secId;
        if (!active || !devId || !secId || !serviceRegistered) {
            return;
        }
        const path = deviceIdToPath[devId];
        if (!path) {
            return;
        }
        const session = markSessionOpened(path);
        const gen = requestGeneration;
        const reply = callDeviceMethod(path, "ReadSection", [secId, locale]);
        handlePendingReply(reply, function (val) {
            if (ReconnectState.isStaleGeneration(gen, requestGeneration) || openedSessionPaths[path] !== session) {
                return;
            }
            try {
                const snap = JSON.parse(String(val));
                applySnapshot(snap, path);
            } catch (err) {
                serviceError = tr("Failed to read section: ", "Ошибка чтения раздела: ") + err;
            }
        }, function (msg, errName) {
            if (ReconnectState.isStaleGeneration(gen, requestGeneration)) {
                return;
            }
            reportDeviceError(session, errName, msg);
        });
    }

    function readMetrics(deviceId, token) {
        const devId = String(deviceId || "");
        const path = deviceIdToPath[devId];
        if (!path || !serviceRegistered) {
            if (token) {
                metricsReply(token, null);
            }
            return;
        }
        markSessionOpened(path);
        const gen = requestGeneration;
        const reply = callDeviceMethod(path, "ReadMetrics", [locale]);
        handlePendingReply(reply, function (val) {
            if (ReconnectState.isStaleGeneration(gen, requestGeneration)) {
                return;
            }
            try {
                const parsed = JSON.parse(String(val));
                const list = Array.isArray(parsed)
                    ? parsed
                    : (parsed && Array.isArray(parsed.metrics) ? parsed.metrics : null);
                if (!list) {
                    if (token) {
                        metricsReply(token, null);
                    }
                    return;
                }
                if (overviewsById[devId]) {
                    const updated = Object.assign({}, overviewsById[devId], { metrics: list });
                    const ovCopy = Object.assign({}, overviewsById);
                    ovCopy[devId] = updated;
                    overviewsById = ovCopy;
                    rebuildOverviewsArray();
                }
                if (token) {
                    metricsReply(token, list);
                }
            } catch (err) {
                if (token) {
                    metricsReply(token, null);
                }
            }
        }, function (msg, errName) {
            if (ReconnectState.isStaleGeneration(gen, requestGeneration)) {
                return;
            }
            if (token) {
                if (/busy/i.test(String(errName || "")) || /busy/i.test(String(msg || ""))) {
                    metricsSkipped(token);
                } else {
                    metricsReply(token, null);
                }
            }
        });
    }

    function setControl(deviceId, controlId, value, confirmed, expectsReconnect) {
        const devId = String(deviceId || "");
        if (!deviceIdToPath[devId]) {
            return;
        }
        const entry = {
            deviceId: devId,
            controlId: String(controlId),
            value: value,
            confirmed: Boolean(confirmed),
            expectsReconnect: Boolean(expectsReconnect),
            path: deviceIdToPath[devId]
        };
        // An accepted edit belongs to this device, not to the current popup view.
        // Device removal and service owner changes discard pending writes.
        if (busy || pendingControlWrites.length > 0) {
            const next = pendingControlWrites.filter(function (e) {
                return !(e.deviceId === entry.deviceId && e.controlId === entry.controlId);
            });
            next.push(entry);
            pendingControlWrites = next;
            return;
        }
        sendControlNow(entry);
    }

    function flushNextControlWrite() {
        if (busy) {
            return;
        }
        const queue = pendingControlWrites.filter(function (e) {
            return deviceIdToPath[e.deviceId] === e.path;
        });
        if (queue.length === 0) {
            if (pendingControlWrites.length !== 0) {
                pendingControlWrites = [];
            }
            return;
        }
        const nextEntry = queue[0];
        pendingControlWrites = queue.slice(1);
        sendControlNow(nextEntry);
    }

    function sendControlNow(entry) {
        const devId = entry.deviceId;
        const controlId = entry.controlId;
        const value = entry.value;
        const confirmed = entry.confirmed;
        const expectsReconnect = entry.expectsReconnect;
        const path = deviceIdToPath[devId];
        if (!path) {
            return;
        }
        const gen = requestGeneration;
        const reply = callDeviceMethod(path, "SetControl", [String(controlId), JSON.stringify(value), Boolean(confirmed), locale]);
        if (!reply) {
            Qt.callLater(flushNextControlWrite);
            return;
        }
        if (expectsReconnect) {
            reconnectingDeviceId = devId;
            reconnectingSawDrop = false;
            reconnectGrace.interval = 8000;
            reconnectGrace.restart();
        }
        const session = markSessionOpened(path);
        busy = true;
        clearErrors();
        handlePendingReply(reply, function (val) {
            busy = false;
            if (ReconnectState.isStaleGeneration(gen, requestGeneration)) {
                if (!active) {
                    closeSessionByPath(path);
                }
                return;
            }
            try {
                const snap = JSON.parse(String(val));
                applySnapshot(snap, path);
                if (ReconnectState.shouldRestartPostAckGrace(reconnectingDeviceId, devId, expectsReconnect, reconnectingSawDrop)) {
                    reconnectGrace.interval = 5000;
                    reconnectGrace.restart();
                }
            } catch (err) {
                serviceError = tr("Failed to apply change: ", "Ошибка применения: ") + err;
            }
            if (!active && openedSessionPaths[path] && (!expectsReconnect || reconnectingDeviceId !== devId)) {
                closeSessionByPath(path);
            }
        }, function (msg, errName) {
            pendingControlWrites = pendingControlWrites.filter(e => e.path !== path);
            busy = false;
            if (ReconnectState.isStaleGeneration(gen, requestGeneration)) {
                if (!active) {
                    closeSessionByPath(path);
                }
                return;
            }
            if (ReconnectState.shouldSwallowWriteError(reconnectingDeviceId, devId, expectsReconnect, reconnectingSawDrop)) {
                return;
            }
            if (!active && openedSessionPaths[path] === session) {
                closeSessionByPath(path);
                return;
            }
            if (reportDeviceError(session, errName, msg)) {
                // Rebuild editor from fresh snapshot on PRECONDITION_FAILED or write error
                fetchOverviewByPath(path);
                if (activeSectionDeviceId === devId && activeSectionId.length > 0) {
                    fetchSection(devId, activeSectionId);
                }
            }
        });
    }

    function invokeAction(deviceId, actionId, args, confirmed, expectsReconnect, background) {
        const devId = String(deviceId || "");
        const path = deviceIdToPath[devId];
        if (!path || (!background && busy) || !serviceRegistered) {
            return;
        }
        const gen = requestGeneration;
        const reply = callDeviceMethod(
            path,
            "InvokeAction",
            [String(actionId), JSON.stringify(args || ({})), Boolean(confirmed), locale]
        );
        if (!background) {
            if (expectsReconnect) {
                reconnectingDeviceId = devId;
                reconnectingSawDrop = false;
                reconnectGrace.interval = 8000;
                reconnectGrace.restart();
            }
            busy = true;
            clearErrors();
        }
        const session = markSessionOpened(path);
        handlePendingReply(reply, function (val) {
            if (!background) {
                busy = false;
            }
            if (ReconnectState.isStaleGeneration(gen, requestGeneration)) {
                return;
            }
            try {
                const snap = JSON.parse(String(val));
                applySnapshot(snap, path);
                if (!background && ReconnectState.shouldRestartPostAckGrace(reconnectingDeviceId, devId, expectsReconnect, reconnectingSawDrop)) {
                    reconnectGrace.interval = 5000;
                    reconnectGrace.restart();
                }
            } catch (err) {
                if (!background) {
                    serviceError = tr("Action failed: ", "Ошибка действия: ") + err;
                }
            }
        }, function (msg, errName) {
            if (!background) {
                busy = false;
            }
            if (ReconnectState.isStaleGeneration(gen, requestGeneration)) {
                return;
            }
            if (!background && ReconnectState.shouldSwallowWriteError(reconnectingDeviceId, devId, expectsReconnect, reconnectingSawDrop)) {
                return;
            }
            if (!background) {
                if (!reportDeviceError(session, errName, msg)) {
                    return;
                }
                if (active) {
                    fetchOverviewByPath(path);
                    if (activeSectionDeviceId === devId && activeSectionId.length > 0) {
                        fetchSection(devId, activeSectionId);
                    }
                }
            }
        });
    }

    function closeSessionByPath(objectPath) {
        const path = String(objectPath || "");
        if (!openedSessionPaths[path]) {
            return;
        }
        const next = Object.assign({}, openedSessionPaths);
        delete next[path];
        openedSessionPaths = next;
        callDeviceMethod(path, "CloseSession", []);
    }

    function closeSession(deviceId) {
        const path = deviceIdToPath[String(deviceId || "")];
        if (!path || !serviceRegistered) {
            return;
        }
        closeSessionByPath(path);
    }

    function closeAllOpenedSessions() {
        const paths = Object.keys(openedSessionPaths || ({}));
        openedSessionPaths = ({});
        for (let i = 0; i < paths.length; ++i) {
            callDeviceMethod(paths[i], "CloseSession", []);
        }
    }

    onActiveChanged: {
        bumpGeneration();
        if (active) {
            clearErrors();
            assets.beginSession();
            if (serviceRegistered) {
                const generation = requestGeneration;
                bus.checkOwner(function () {
                    if (generation === client.requestGeneration) {
                        client.refreshDevices(true);
                    }
                });
            }
        } else {
            cancelPendingOverviewFetches();
            closeAllOpenedSessions();
        }
    }

    function handlePendingReply(reply, onSuccess, onError) {
        if (!reply) {
            const msg = tr("D-Bus call failed", "Ошибка D-Bus");
            if (onError) {
                onError(msg, "org.freedesktop.DBus.Error.ServiceUnknown");
            } else {
                serviceError = msg;
            }
            return;
        }
        const ownerGeneration = bus.ownerGeneration;
        function process() {
            if (ownerGeneration !== bus.ownerGeneration) {
                return;
            }
            if (reply.isError) {
                const msg = (reply.error && reply.error.message)
                    ? String(reply.error.message)
                    : tr("D-Bus call failed", "Ошибка D-Bus");
                const name = (reply.error && reply.error.name) ? String(reply.error.name) : "";
                if (onError) {
                    onError(msg, name);
                } else {
                    serviceError = msg;
                }
            } else {
                onSuccess(reply.value, reply.values);
            }
        }
        function deliver() {
            // Pending D-Bus replies can outlive the applet during teardown.
            if (!bus) {
                return;
            }
            // Legacy registration stays true across a direct owner swap. A reply
            // from the previous process can arrive before the next polling tick.
            if (bus.watching && !bus.supportsSignals && ownerGeneration === bus.ownerGeneration) {
                bus.checkOwner(process);
            } else {
                process();
            }
        }
        if (reply.isFinished) {
            deliver();
        } else {
            reply.finished.connect(deliver);
        }
    }

    Timer {
        id: overviewDebounceTimer
        interval: 50
        repeat: false
        onTriggered: client.flushPendingOverviewFetches()
    }

    Timer {
        id: reconnectGrace
        objectName: "reconnectGrace"
        interval: 8000
        onTriggered: {
            client.reconnectingDeviceId = "";
            client.reconnectingSawDrop = false;
            if (client.active) {
                client.refreshDevices(false);
            } else {
                client.closeAllOpenedSessions();
            }
        }
    }

    Timer {
        id: reconnectBannerDelay
        interval: 1000
        onTriggered: {
            // Do not display an error banner when daemon is simply not installed/running on idle Sound tab.
            if (client.activeSectionId.length > 0) {
                client.serviceError = client.tr(
                    "Connection to open-audioctl daemon was lost.",
                    "Потеряна связь со службой open-audioctl."
                );
            }
        }
    }

    onServiceRegisteredChanged: {
        if (serviceRegistered) {
            reconnectBannerDelay.stop();
            clearErrors();
            if (active) {
                refreshDevices(false);
            }
        } else {
            clearAllDeviceState();
            reconnectBannerDelay.restart();
        }
    }

    AudioBus {
        id: bus
        active: client.active
        devicePaths: client.devicePaths

        onOwnerLeaving: client.closeAllOpenedSessions()
        onRecommendationsChanged: client.recommendationsChanged()
        onManagerChanged: {
            if (bus.supportsSignals || (!client.loading && !client.managerRequest)) {
                client.fetchManagerDevicePaths();
            }
        }

        onDriversReloaded: {
            client.assets.clear();
            if (client.active) {
                client.refreshDevices(false);
            }
        }

        onOverviewChanged: function (path) {
            client.scheduleOverviewFetch(path);
        }

        onSectionChanged: function (path, sectionId) {
            if (!client.active) {
                return;
            }
            const devId = client.pathToDeviceId[path];
            if (devId && devId === client.activeSectionDeviceId && sectionId === client.activeSectionId) {
                client.fetchSection(devId, sectionId);
            }
        }

        onAssetChanged: function (assetId) {
            client.assets.ensure(assetId);
        }
    }

    Component.onDestruction: closeAllOpenedSessions()
}
