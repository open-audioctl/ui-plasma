.pragma library

function validIPv6(address) {
    // An embedded IPv4 address occupies the last two groups.
    if (address.includes(".")) {
        const end = address.lastIndexOf(":") + 1;
        const octets = address.slice(end).split(".");
        if (octets.length !== 4 || !octets.every(o => /^(0|[1-9]\d{0,2})$/.test(o) && Number(o) <= 255)) {
            return false;
        }
        address = address.slice(0, end) + "0:0";
    }
    const halves = address.split("::");
    const groups = halves.filter(Boolean).join(":");
    const parts = groups ? groups.split(":") : [];
    return (halves.length === 1 ? parts.length === 8 : halves.length === 2 && parts.length < 8)
        && parts.every(p => /^[0-9a-f]{1,4}$/i.test(p));
}

function validCredentials(userInfo) {
    const split = userInfo.indexOf(":");
    if (split <= 0 || userInfo.includes("@")) {
        return false;
    }
    try {
        const user = decodeURIComponent(userInfo.slice(0, split));
        const pass = decodeURIComponent(userInfo.slice(split + 1));
        return !user.includes(":") && [user, pass].every(part => part.length > 0
            && !/[\x00-\x1f\x7f-\x9f]/.test(part)
            && encodeURIComponent(part).replace(/%../g, "_").length <= 255);
    } catch (error) {
        return false;
    }
}

function problem(raw) {
    const url = raw.trim();
    if (/[\x00-\x1f\x7f-\x9f]/.test(raw) || /\s/.test(url)) {
        return "address";
    }
    if (!url) {
        return "";
    }
    const scheme = /^(https?|socks5h?):\/\//i.exec(url);
    if (!scheme) {
        return "scheme";
    }
    const authority = url.slice(scheme[0].length).replace(/\/$/, "");
    if (/[/?#]/.test(authority)) {
        return "address";
    }
    const at = authority.lastIndexOf("@");
    if (at >= 0 && (!validCredentials(authority.slice(0, at)) || authority.includes("\\"))) {
        return "credentials";
    }
    const endpoint = /^(?:([a-z0-9_.-]+)|\[([^\]]+)\])(?::(\d+))?$/i.exec(authority.slice(at + 1));
    if (!endpoint || (endpoint[1] ? /^\.+$/.test(endpoint[1]) : !validIPv6(endpoint[2]))) {
        return "address";
    }
    const port = endpoint[3];
    return port !== undefined && (Number(port) < 1 || Number(port) > 65535) ? "address" : "";
}
