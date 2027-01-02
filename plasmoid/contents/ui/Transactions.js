.pragma library
.import "Release.js" as Release
.import "Deb.js" as Deb
.import "Recommendations.js" as Rules

const _base = 'open-audioctl';
const _drivers = ['razer', 'sony', 'soundcore', 'technics', 'fifine'];
const _reasons = {
    missing: ['driver_missing', 'base_missing', 'base_outdated'],
    bound: ['ready'],
    busy: ['active_job'],
    conflict: ['other_owner', 'user_override'],
    error: ['invalid_manifest', 'binary_unavailable', 'access_denied', 'incompatible',
        'launch_failed', 'probe_rejected', 'driver_crashed'],
};
const _terminals = ['konsole', 'foot', 'kitty', 'alacritty', 'gnome-terminal', 'xterm', 'xdg-terminal-exec'];

// AUR shares the release version, even if different distributions need
// different .deb files. A split release must still agree on that version.
function _target(env, id, name) {
    if (!Array.isArray(Release.PACKAGES)) {
        return '';
    }
    let version = '';
    for (const pin of Release.PACKAGES) {
        if (!pin || pin.driverId !== id || pin.package !== name) {
            continue;
        }
        if (env.family === 'deb' && (pin.architecture !== env.architecture
                || !Array.isArray(pin.distributions) || !pin.distributions.includes(env.distribution))) {
            continue;
        }
        if (typeof pin.version !== 'string' || !/^\d+\.\d+\.\d+-\d+$/.test(pin.version)
                || (version && (env.family === 'deb' || pin.version !== version))) {
            return '';
        }
        version = pin.version;
    }
    return version;
}

// Both channels publish numeric X.Y.Z-N releases. Other local version
// schemes need their native comparator. Never guess that they are older.
function _needsUpdate(installed, target) {
    if (installed === undefined) {
        return true;
    }
    if (installed === target) {
        return false;
    }
    if (typeof installed !== 'string' || !/^(?:\d+:)?\d+\.\d+\.\d+-\d+$/.test(installed)) {
        return null;
    }
    const parts = installed.split(':');
    if (parts.length === 2 && Number(parts[0]) > 0) {
        return false;
    }
    const current = parts.pop().split(/[.-]/);
    const next = target.split(/[.-]/);
    for (let i = 0; i < next.length; i++) {
        const a = Number(current[i]);
        const b = Number(next[i]);
        if (!Number.isSafeInteger(a) || !Number.isSafeInteger(b)) {
            return null;
        }
        if (a !== b) {
            return a < b;
        }
    }
    return false;
}

function _platformError(env) {
    const arch = env.family === 'arch';
    if (arch ? env.distribution !== 'arch' : env.family !== 'deb' || !Deb.supports(env.distribution)) {
        return 'unsupported_system';
    }
    return env.architecture === (arch ? 'x86_64' : 'amd64') ? '' : 'unsupported_architecture';
}

function installedAtTarget(env, name) {
    const id = name === _base ? '' : _drivers.find(driver => name === _base + '-driver-' + driver);
    if (id === undefined || _platformError(env)) {
        return false;
    }
    const target = _target(env, id, name);
    return target !== '' && _needsUpdate(env.installed[name], target) === false;
}

function plan(environment, record, preferredHelper) {
    const result = {
        driverId: '', packages: [], source: 'manual', helper: '', url: 'https://github.com/open-audioctl/daemon',
        command: '', error: '', terminal: _terminals.includes(environment.terminal) ? environment.terminal : '',
    };
    function stop(error) {
        result.error = error;
        return result;
    }

    if (record !== null) {
        const model = Rules.model(record?.modelId);
        if (!model || model.driverId !== record.driverId || !_drivers.includes(model.driverId)
                || !model.rules.some(rule => rule.transport === record.transport && rule.role === record.role)
                || typeof record.state !== 'string' || !Array.isArray(_reasons[record.state])
                || !_reasons[record.state].includes(record.reason)) {
            return stop('invalid_record');
        }
        result.driverId = model.driverId;
        result.url = 'https://github.com/open-audioctl/driver-' + model.driverId;
    }
    const reason = record?.reason;
    if (record?.state === 'busy' || record?.state === 'conflict'
            || reason === 'access_denied' || reason === 'probe_rejected') {
        return stop(reason);
    }
    if (environment.running || environment.status === 'checking' || environment.status === 'starting') {
        return stop('busy');
    }
    if (environment.status === 'failed') {
        return stop('activation_required');
    }
    const platformError = _platformError(environment);
    if (platformError) {
        return stop(platformError);
    }

    const installed = environment.installed;
    const absent = reason === 'base_missing' || environment.status === 'absent';
    const legacy = reason === 'base_outdated' || environment.status === 'legacy';
    if (absent && installed[_base] !== undefined) {
        return stop('activation_required');
    }
    // Driver packages depend on the system package. Even a driver-only
    // command would unexpectedly pull in a second daemon for local users.
    if (installed[_base] === undefined && (legacy || environment.status === 'ready'
            || (record && reason !== 'base_missing'))) {
        return stop('local_base');
    }

    const packages = [];
    for (const id of result.driverId ? ['', result.driverId] : ['']) {
        const name = id ? _base + '-driver-' + id : _base;
        if (id && record.state !== 'missing' && installed[name] === undefined) {
            return stop(reason);
        }
        const target = _target(environment, id, name);
        if (!target) {
            return stop('missing_pin');
        }
        const needed = _needsUpdate(installed[name], target);
        if (needed === null) {
            return stop('unknown_version');
        }
        if (needed) {
            packages.push(name);
        } else if (!id && legacy) {
            return stop('restart_required');
        }
    }
    if (!packages.length) {
        if (reason === 'driver_missing') {
            return stop('not_registered');
        }
        return stop(reason || 'up_to_date');
    }
    if (environment.family === 'arch') {
        result.packages = packages;
        result.url = 'https://aur.archlinux.org/packages/' + packages[packages.length - 1];
        if (environment.yay === true && (preferredHelper === 'yay' || environment.paru !== true)) {
            result.helper = 'yay';
        } else if (environment.paru === true) {
            result.helper = 'paru';
        } else {
            return stop('no_helper');
        }
        result.source = 'aur';
        result.command = result.helper + ' -S --needed -- ' + packages.join(' ');
    } else {
        const command = Deb.command(packages, environment.distribution);
        if (!command) {
            return stop('missing_pin');
        }
        result.packages = packages;
        result.source = 'github';
        result.command = command;
    }
    return result;
}
