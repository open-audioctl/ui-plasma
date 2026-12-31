.pragma library

// Converts both JS Arrays and Qt QVariantList values (produced inside Repeater/Instantiator
// delegates) into a standard JS Array with zero copy when already a JS Array.
function toList(val) {
    if (!val || typeof val === "string") {
        return [];
    }
    if (Array.isArray(val)) {
        return val;
    }
    if (typeof val.length === "number" && val.length >= 0) {
        const out = [];
        for (let i = 0; i < val.length; ++i) {
            out.push(val[i]);
        }
        return out;
    }
    return [];
}

function isHardwareDriver(snap) {
    return Boolean(snap && snap.device && String(snap.device.driverId || "") !== "system");
}

function matchSnapshotByNode(overviews, fieldName, nodeName, excludeDeviceId) {
    const list = toList(overviews);
    const target = String(nodeName || "");
    const excluded = String(excludeDeviceId || "");
    if (target.length === 0) {
        return null;
    }
    let systemFallback = null;
    for (let i = 0; i < list.length; ++i) {
        const snap = list[i];
        if (!snap || !snap.device) {
            continue;
        }
        if (excluded.length > 0 && String(snap.device.id || "") === excluded) {
            continue;
        }
        if (toList(snap[fieldName]).indexOf(target) >= 0) {
            if (isHardwareDriver(snap)) {
                return snap;
            }
            if (!systemFallback) {
                systemFallback = snap;
            }
        }
    }
    return systemFallback;
}

function normalizeObjectPath(raw) {
    if (raw === null || raw === undefined) {
        return "";
    }
    if (typeof raw === "string") {
        return raw;
    }
    if (typeof raw === "object" && raw.value !== undefined) {
        return String(raw.value);
    }
    return String(raw);
}

function normalizePathList(rawList) {
    if (!rawList) {
        return [];
    }
    const out = [];
    const len = rawList.length !== undefined ? rawList.length : 0;
    for (let i = 0; i < len; ++i) {
        const p = normalizeObjectPath(rawList[i]);
        if (p.length > 0 && out.indexOf(p) < 0) {
            out.push(p);
        }
    }
    return out;
}

function operationActiveIds(overviews, sectionsByDevice) {
    const result = {};
    const list = toList(overviews);
    const sections = sectionsByDevice || ({});
    for (let i = 0; i < list.length; ++i) {
        const snap = list[i];
        if (!snap || !snap.device || !snap.device.id) {
            continue;
        }
        const devId = String(snap.device.id);
        const notices = toList(snap.notices);
        const hasOpNotice = notices.some(function (n) {
            return n && n.category === "operation";
        });
        const quick = toList(snap.quickControls);
        const hasQuickProg = quick.some(function (c) {
            return c && c.kind === "progress" && c.state === "running";
        });
        let hasSecProg = false;
        const secMap = sections[devId];
        if (secMap) {
            const secKeys = Object.keys(secMap);
            for (let j = 0; j < secKeys.length && !hasSecProg; ++j) {
                const sec = secMap[secKeys[j]];
                const groups = toList(sec ? sec.groups : null);
                for (let g = 0; g < groups.length && !hasSecProg; ++g) {
                    const ctrls = toList(groups[g] ? groups[g].controls : null);
                    if (ctrls.some(function (c) {
                        return c && c.kind === "progress" && c.state === "running";
                    })) {
                        hasSecProg = true;
                    }
                }
            }
        }
        if (hasOpNotice || hasQuickProg || hasSecProg) {
            result[devId] = true;
        }
    }
    return result;
}
