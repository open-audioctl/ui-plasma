pragma ComponentBehavior: Bound

import QtQuick
import "Recommendations.js" as Rules

Item {
    id: state

    visible: false
    property bool active: false
    property int generation: 0
    property string status: "checking"
    property string reason: ""
    property double revision: -1
    property var records: []
    property var laterIds: []
    property var hiddenIds: []
    readonly property var offers: records.filter(record => !laterIds.includes(record.modelId) && !hiddenIds.includes(record.modelId))

    signal observed()

    onActiveChanged: reset()

    function reset() {
        generation++;
        status = "checking";
        reason = "";
        revision = -1;
        records = [];
    }

    function setStatus(next, detail) {
        if (!active) {
            return;
        }
        status = next;
        reason = detail;
    }

    function defer(modelId) {
        if (records.some(record => record.modelId === modelId) && !laterIds.includes(modelId)) {
            laterIds = laterIds.concat([modelId]);
        }
    }

    function restore(modelId) {
        laterIds = modelId ? laterIds.filter(id => id !== modelId) : [];
    }

    // Only completed observations can end a connection. Closing the panel,
    // restarting a service or receiving an initial pending scan cannot.
    function publish(next) {
        if (laterIds.length) {
            const remaining = laterIds.filter(id => next.some(record => record.modelId === id));
            if (remaining.length !== laterIds.length) {
                laterIds = remaining;
            }
        }
        if (records.length !== next.length || next.some((record, i) => {
            const previous = records[i];
            return record.modelId !== previous.modelId || record.transport !== previous.transport
                || record.role !== previous.role || record.reason !== previous.reason
                || record.state !== previous.state || record.deviceKey !== previous.deviceKey;
        })) {
            records = next;
        }
        observed();
    }

    function acceptLocal(candidates, token) {
        if (!active || token !== generation || (status !== "absent" && status !== "legacy")) {
            return false;
        }
        const next = Rules.suggest(candidates).map(match => Object.assign({}, match, {
            state: "missing",
            reason: status === "legacy" ? "base_outdated" : "base_missing"
        }));
        publish(next);
        return true;
    }

    function acceptSnapshot(raw, token) {
        if (!active || token !== generation) {
            return false;
        }
        let data = raw;
        if (typeof raw === "string") {
            if (raw.length > 65536) {
                return false;
            }
            try {
                data = JSON.parse(raw);
            } catch (error) {
                return false;
            }
        }
        if (data?.schemaVersion !== 1 || !Number.isSafeInteger(data.revision) || data.revision < 0
                || typeof data.ready !== "boolean" || !Array.isArray(data.recommendations)
                || data.recommendations.length > 256 || data.revision < revision) {
            return false;
        }
        if (!data.ready) {
            if (data.revision !== 0 || data.recommendations.length) {
                return false;
            }
            setStatus("starting", "");
            return true;
        }
        if (data.revision === 0) {
            return false;
        }
        if (data.revision === revision) {
            setStatus("ready", "");
            observed();
            return true;
        }
        const next = [];
        const seen = new Set();
        for (const entry of data.recommendations) {
            const model = Rules.model(entry?.modelId);
            if (!model || seen.has(model.driverId) || entry.driverId !== model.driverId
                    || !model.rules.some(rule => rule.transport === entry.transport && rule.role === entry.role)) {
                continue;
            }
            seen.add(model.driverId);
            next.push(entry);
        }
        revision = data.revision;
        setStatus("ready", "");
        publish(next);
        return true;
    }
}
