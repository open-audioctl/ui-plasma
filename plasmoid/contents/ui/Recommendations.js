.pragma library
.import "Catalog.js" as Catalog

function model(modelId) {
    for (const entry of Catalog.DATA.models) {
        if (entry.modelId === modelId) {
            return entry;
        }
    }
    return null;
}

function _fold(text) {
    return typeof text === 'string'
        ? text.trim().replace(/[A-Z]/g, letter => letter.toLowerCase()) : '';
}

function _usbPort(transport) {
    return typeof transport.sysfsPort === 'string' ? transport.sysfsPort.trim() : '';
}

function _matches(rule, transport, bluetooth) {
    if (rule.transport !== transport.kind) {
        return false;
    }
    if (transport.kind === 'usb_hid' || transport.kind === 'usb_control') {
        if (transport.vid !== rule.vid || transport.pid !== rule.pid
                || (rule.interfaceNumber !== undefined && transport.interfaceNumber !== rule.interfaceNumber)) {
            return false;
        }
        const pages = transport.usagePages;
        return transport.kind !== 'usb_hid' || rule.usagePage === undefined
            || !Array.isArray(pages) || pages.length === 0 || pages.includes(rule.usagePage);
    }

    const nameMatches = bluetooth.name
        ? rule.names.some(name => _fold(name) === bluetooth.name)
        : rule.allowUnnamed === true && rule.uuids && rule.uuids.length > 0;
    return nameMatches
        && (!rule.uuids || rule.uuids.some(uuid => bluetooth.uuids.includes(_fold(uuid))))
        && (!rule.modaliasPrefixes || (bluetooth.modalias
            && rule.modaliasPrefixes.some(prefix => bluetooth.modalias.startsWith(_fold(prefix)))))
        && (!rule.requireAudio || bluetooth.hasAudio);
}

function _prefer(candidate, incumbent) {
    const candidateAccessory = candidate.role === 'dongle' || candidate.role === 'accessory';
    const incumbentAccessory = incumbent.role === 'dongle' || incumbent.role === 'accessory';
    if (candidateAccessory !== incumbentAccessory) {
        return candidateAccessory;
    }
    return candidate.modelId < incumbent.modelId;
}

// False marks an ambiguous endpoint, while null means no rule matched.
function _classify(transport) {
    if (!transport) {
        return null;
    }
    let bluetooth;
    if (transport.kind === 'bluetooth') {
        if (transport.connected !== true || transport.blocked !== false) {
            return null;
        }
        const uuids = Array.isArray(transport.uuids) ? transport.uuids.map(_fold) : [];
        const modalias = _fold(transport.modalias);
        bluetooth = {
            name: _fold(transport.name),
            uuids,
            modalias: /^(usb|bluetooth):v[0-9a-f]{4}p[0-9a-f]{4}d[0-9a-f]{4}$/.test(modalias) ? modalias : '',
            hasAudio: uuids.some(uuid => /^0000(110b|111e|1108)-0000-1000-8000-00805f9b34fb$/.test(uuid)),
        };
    } else if (!['usb_hid', 'usb_control'].includes(transport.kind) || !_usbPort(transport)) {
        return null;
    }

    let match = null;
    for (const entry of Catalog.DATA.models) {
        for (const rule of entry.rules) {
            if (!_matches(rule, transport, bluetooth)) {
                continue;
            }
            if (match && match.modelId !== entry.modelId) {
                return false;
            }
            const record = {
                modelId: entry.modelId,
                driverId: entry.driverId,
                transport: rule.transport,
                role: rule.role,
            };
            if (!match || _prefer(record, match)) {
                match = record;
            }
        }
    }
    return match;
}

function identify(transport) {
    return _classify(transport) || null;
}

function suggest(candidates) {
    const endpoints = new Map();
    const byDriver = new Map();
    for (const candidate of candidates) {
        const transport = candidate.transport;
        const match = _classify(transport);
        if (match === null) {
            continue;
        }
        const key = ['usb_hid', 'usb_control'].includes(transport.kind)
            ? 'usb:' + _usbPort(transport)
            : 'bt:' + (_fold(transport.address) || candidate.endpointId || '');
        // A record without a physical key cannot conflict with a different record.
        const endpoint = key === 'bt:' ? candidate : key;
        const previous = endpoints.get(endpoint);
        if (previous === false || match === false || (previous && previous.modelId !== match.modelId)) {
            endpoints.set(endpoint, false);
        } else if (!previous || _prefer(match, previous)) {
            endpoints.set(endpoint, match);
        }
    }
    for (const match of endpoints.values()) {
        if (!match) {
            continue;
        }
        const previous = byDriver.get(match.driverId);
        if (!previous || _prefer(match, previous)) {
            byDriver.set(match.driverId, match);
        }
    }
    return Array.from(byDriver.values()).sort((left, right) => {
        if (left.modelId === right.modelId) {
            return 0;
        }
        return left.modelId < right.modelId ? -1 : 1;
    });
}

function _unwrap(value) {
    while (value && typeof value === 'object' && !Array.isArray(value)) {
        if (value.value !== undefined) {
            value = value.value;
        } else if (typeof value.type === 'string' && value.data !== undefined) {
            value = value.data;
        } else {
            break;
        }
    }
    return value;
}

function bluetoothCandidates(raw) {
    if (typeof raw === 'string') {
        try {
            raw = JSON.parse(raw);
        } catch (error) {
            return [];
        }
    }
    if (!raw || raw.isError) {
        return [];
    }
    let objects = _unwrap(raw);
    if (Array.isArray(objects) && objects.length === 1) {
        objects = _unwrap(objects[0]);
    }
    if (!objects || typeof objects !== 'object' || Array.isArray(objects)) {
        return [];
    }

    const candidates = [];
    for (const path of Object.keys(objects)) {
        const interfaces = _unwrap(objects[path]);
        const properties = interfaces && _unwrap(interfaces['org.bluez.Device1']);
        if (!properties || typeof properties !== 'object') {
            continue;
        }
        const uuids = _unwrap(properties.UUIDs);
        const transport = {
            kind: 'bluetooth',
            uuids: uuids && typeof uuids.length === 'number' && typeof uuids !== 'string'
                ? Array.from(uuids, _unwrap).filter(uuid => typeof uuid === 'string') : [],
            connected: _unwrap(properties.Connected) === true,
            blocked: _unwrap(properties.Blocked) !== false,
        };
        const name = _unwrap(properties.Name);
        const modalias = _unwrap(properties.Modalias);
        if (typeof name === 'string') {
            transport.name = name;
        }
        if (typeof modalias === 'string') {
            transport.modalias = modalias;
        }
        // Object paths and addresses identify physical devices. Keep only a
        // per-reply endpoint ID for local matching.
        candidates.push({ endpointId: 'bt:' + candidates.length, transport });
    }
    return candidates;
}
