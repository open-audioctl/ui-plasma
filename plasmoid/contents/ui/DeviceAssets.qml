import QtQuick

QtObject {
    id: assetStore

    // Per-driver-generation asset cache: assetId -> data URL (or "" only on permanent INVALID_ARGS)
    property var cache: ({})
    property var inFlight: ({})
    // Transient GetAsset failures are suppressed only until the next active open or DriversReloaded
    property var failedInSession: ({})
    property int generation: 0

    signal requested(string assetId, int generation)

    function bytesToBase64(raw) {
        if (raw === null || raw === undefined) {
            return "";
        }
        if (typeof raw === "string") {
            return raw;
        }
        let bytes = null;
        if (raw instanceof ArrayBuffer) {
            bytes = new Uint8Array(raw);
        } else if (ArrayBuffer.isView(raw)) {
            bytes = new Uint8Array(raw.buffer, raw.byteOffset, raw.byteLength);
        } else if (Array.isArray(raw)) {
            bytes = raw;
        } else {
            return "";
        }
        const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
        let out = "";
        const len = bytes.length;
        for (let i = 0; i < len; i += 3) {
            const b0 = bytes[i] & 0xff;
            const has1 = (i + 1) < len;
            const has2 = (i + 2) < len;
            const b1 = has1 ? (bytes[i + 1] & 0xff) : 0;
            const b2 = has2 ? (bytes[i + 2] & 0xff) : 0;
            const triplet = (b0 << 16) | (b1 << 8) | b2;
            out += alphabet[(triplet >> 18) & 0x3f];
            out += alphabet[(triplet >> 12) & 0x3f];
            out += has1 ? alphabet[(triplet >> 6) & 0x3f] : "=";
            out += has2 ? alphabet[triplet & 0x3f] : "=";
        }
        return out;
    }

    function clear() {
        generation += 1;
        cache = ({});
        inFlight = ({});
        failedInSession = ({});
    }

    function beginSession() {
        failedInSession = ({});
    }

    function ensure(assetId) {
        const aid = String(assetId || "").trim();
        if (aid.length === 0) {
            return;
        }
        if (cache[aid] !== undefined || inFlight[aid] === true || failedInSession[aid] === true) {
            return;
        }
        const drvGen = generation;
        const nextInflight = Object.assign({}, inFlight);
        nextInflight[aid] = true;
        inFlight = nextInflight;
        requested(aid, drvGen);
    }

    function complete(aid, values, drvGen) {
        if (drvGen !== undefined && drvGen !== generation) {
            return;
        }
        const nextInflight = Object.assign({}, inFlight);
        delete nextInflight[aid];
        inFlight = nextInflight;

        const mimeType = (values && values.length > 0 && values[0]) ? String(values[0]) : "image/png";
        const rawData = (values && values.length > 1) ? values[1] : null;
        const b64 = bytesToBase64(rawData);
        if (b64.length > 0) {
            const nextCache = Object.assign({}, cache);
            nextCache[aid] = "data:" + mimeType + ";base64," + b64;
            cache = nextCache;
        } else {
            const nextFailed = Object.assign({}, failedInSession);
            nextFailed[aid] = true;
            failedInSession = nextFailed;
        }
    }

    function handleAssetError(aid, errName, drvGen) {
        if (drvGen !== undefined && drvGen !== generation) {
            return;
        }
        const nextInflight = Object.assign({}, inFlight);
        delete nextInflight[aid];
        inFlight = nextInflight;
        if (String(errName || "") === "io.github.open_audioctl.Error.INVALID_ARGS") {
            const nextCache = Object.assign({}, cache);
            nextCache[aid] = "";
            cache = nextCache;
        } else {
            const nextFailed = Object.assign({}, failedInSession);
            nextFailed[aid] = true;
            failedInSession = nextFailed;
        }
    }
}
