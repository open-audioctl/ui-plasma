import QtQuick

Timer {
    id: poll

    readonly property ShellTranslations translations: ShellTranslations {}
    required property bool active
    required property int generation
    property var deviceIds: []
    property var operationActiveIds: ({})
    property bool blocked: false
    property string errorText: ""
    property var pendingByDevice: ({})
    property var trackedOpenIds: []

    readonly property var pending: {
        const keys = Object.keys(pendingByDevice || {});
        return keys.length > 0 ? pendingByDevice[keys[0]] : null;
    }

    signal requested(var token)
    signal received(var metrics, string deviceId)
    signal closeSessionRequested(string deviceId)

    interval: 12000
    repeat: true
    running: active

    function tr(enText, ruText) {
        return translations.tr(enText, ruText);
    }

    function normalizedDeviceIds() {
        const raw = Array.isArray(deviceIds) ? deviceIds : [];
        const seen = {};
        const out = [];
        for (let i = 0; i < raw.length; ++i) {
            const id = String(raw[i] || "").trim();
            if (id.length > 0 && !seen[id]) {
                seen[id] = true;
                out.push(id);
            }
        }
        return out;
    }

    function syncTrackedSessions() {
        if (!active) {
            closeAllSessions();
            return;
        }
        const nextIds = normalizedDeviceIds();
        const nextSet = {};
        for (let i = 0; i < nextIds.length; ++i) {
            nextSet[nextIds[i]] = true;
        }
        const prev = Array.isArray(trackedOpenIds) ? trackedOpenIds : [];
        const pendingCopy = Object.assign({}, pendingByDevice);
        let pendingChanged = false;
        for (let i = 0; i < prev.length; ++i) {
            const oldId = prev[i];
            if (!nextSet[oldId]) {
                if (pendingCopy[oldId]) {
                    delete pendingCopy[oldId];
                    pendingChanged = true;
                }
                closeSessionRequested(oldId);
            }
        }
        if (pendingChanged) {
            pendingByDevice = pendingCopy;
        }
        trackedOpenIds = nextIds;
    }

    function closeAllSessions() {
        const prev = Array.isArray(trackedOpenIds) ? trackedOpenIds : [];
        trackedOpenIds = [];
        reset();
        for (let i = 0; i < prev.length; ++i) {
            closeSessionRequested(prev[i]);
        }
    }

    onGenerationChanged: reset()
    onActiveChanged: {
        if (active) {
            syncTrackedSessions();
        } else {
            closeAllSessions();
        }
    }
    onDeviceIdsChanged: syncTrackedSessions()

    onTriggered: {
        if (blocked) {
            return;
        }
        const targets = normalizedDeviceIds();
        const effective = targets.length > 0 ? targets : [""];
        const ops = operationActiveIds || {};
        for (let i = 0; i < effective.length; ++i) {
            const devId = effective[i];
            if (devId.length > 0 && ops[devId] === true) {
                continue;
            }
            if (pendingByDevice[devId]) {
                continue;
            }
            const token = {
                generation: generation,
                deviceId: devId
            };
            const copy = Object.assign({}, pendingByDevice);
            copy[devId] = token;
            pendingByDevice = copy;
            requested(token);
        }
    }

    function reset() {
        pendingByDevice = ({});
        errorText = "";
    }

    function skip(token) {
        if (!token) {
            return;
        }
        const key = String(token.deviceId || "");
        if (pendingByDevice[key] === token) {
            const copy = Object.assign({}, pendingByDevice);
            delete copy[key];
            pendingByDevice = copy;
        }
    }

    function finish(token, metrics) {
        if (!active || !token) {
            return;
        }
        const key = String(token.deviceId || "");
        if (pendingByDevice[key] !== token || token.generation !== generation) {
            return;
        }
        const copy = Object.assign({}, pendingByDevice);
        delete copy[key];
        pendingByDevice = copy;
        if (metrics === null || metrics === undefined) {
            errorText = tr(
                "Metrics did not refresh. Showing last known values.",
                "Показатели не обновились. Показаны последние известные значения."
            );
            return;
        }
        errorText = "";
        received(metrics, key);
    }
}
