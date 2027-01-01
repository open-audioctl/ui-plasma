.pragma library
.import "ListUtil.js" as ListUtil

function toHex(rgb) {
    return "#" + rgb.map(value => ("0" + value.toString(16)).slice(-2)).join("");
}

function fromHex(text) {
    const match = /^#?([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i.exec(text.trim());
    return match ? match.slice(1).map(pair => parseInt(pair, 16)) : null;
}

function isChannel(control) {
    return control.kind === "range" && control.writable === true && !control.confirm && !control.expectsReconnect
        && control.min === 0 && control.max === 255 && control.step === 1
        && Number.isInteger(control.value) && control.value >= 0 && control.value <= 255;
}

// Keep the original channel descriptors in RGB order. Only an unambiguous
// triplet can replace the individual editors, regardless of the group title.
function decorateGroup(group) {
    const controls = ListUtil.toList(group.controls);
    const candidates = new Map();
    for (const control of controls) {
        const match = /^(.+)_([rgb])$/.exec(control.id);
        if (!match || !isChannel(control)) continue;
        const prefix = match[1];
        if (!candidates.has(prefix)) candidates.set(prefix, {});
        const channels = candidates.get(prefix);
        if (channels[match[2]]) return group;
        channels[match[2]] = control;
    }
    let rgb = null;
    for (const [prefix, candidate] of candidates) {
        if (!candidate.r || !candidate.g || !candidate.b) continue;
        if (rgb) return group;
        const channels = [candidate.r, candidate.g, candidate.b];
        rgb = {prefix, channels, hex: toHex(channels.map(channel => channel.value))};
    }
    if (!rgb) return group;
    return Object.assign({}, group, {rgb, controls: controls.filter(control => !rgb.channels.includes(control))});
}

function colorGroups(groups) {
    return groups.filter(group => group.rgb);
}
