.pragma library

// Pure state-policy helpers for reconnect-prone writes and request generations.

function isPopupBusy(busy, reconnectingDeviceId, reconnectingSawDrop) {
    return Boolean(busy) || (String(reconnectingDeviceId || "").length > 0 && Boolean(reconnectingSawDrop));
}

function shouldSuppressErrorBanner(reconnectingRunning, reconnectingDeviceId, reconnectingSawDrop) {
    return Boolean(reconnectingRunning)
        || (String(reconnectingDeviceId || "").length > 0 && Boolean(reconnectingSawDrop));
}

function shouldSwallowWriteError(reconnectingDeviceId, deviceId, expectsReconnect, reconnectingSawDrop) {
    return String(reconnectingDeviceId || "") === String(deviceId || "")
        && String(deviceId || "").length > 0
        && (Boolean(expectsReconnect) || Boolean(reconnectingSawDrop));
}

function shouldRestartPostAckGrace(reconnectingDeviceId, deviceId, expectsReconnect, reconnectingSawDrop) {
    return Boolean(expectsReconnect)
        && String(reconnectingDeviceId || "") === String(deviceId || "")
        && String(deviceId || "").length > 0
        && !Boolean(reconnectingSawDrop);
}

function isStaleGeneration(requestGeneration, currentGeneration) {
    return Number(requestGeneration) !== Number(currentGeneration);
}
