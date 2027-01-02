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
    const arch = env.family === 'arch';
    let version = '';
    let revision = '';
    for (const pin of Release.PACKAGES) {
        if (!pin || pin.driverId !== id || pin.package !== name) {
            continue;
        }
        if (env.family === 'deb' && (pin.architecture !== env.architecture
                || !Array.isArray(pin.distributions) || !pin.distributions.includes(env.distribution))) {
            continue;
        }
        const selected = arch ? pin.aurVersion : pin.version;
        if (typeof selected !== 'string' || !/^\d+\.\d+\.\d+-\d+$/.test(selected)
                || (arch && (typeof pin.aurRevision !== 'string' || !/^[a-f0-9]{40}$/.test(pin.aurRevision)))
                || (version && (env.family === 'deb' || selected !== version))
                || (arch && revision && pin.aurRevision !== revision)) {
            return '';
        }
        version = selected;
        if (arch) {
            revision = pin.aurRevision;
        }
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

function _aurCommand(packages) {
    if (!Array.isArray(Release.PACKAGES) || !Array.isArray(packages) || packages.length < 1
            || packages.length > 2 || (packages.length === 2 && packages[0] !== _base)) {
        return '';
    }
    const pins = [];
    for (const name of packages) {
        const id = name === _base ? '' : _drivers.find(driver => name === _base + '-driver-' + driver);
        const matches = Release.PACKAGES.filter(pin => pin && pin.package === name);
        if (id === undefined || !matches.length) {
            return '';
        }
        const pin = matches[0];
        if (matches.some(other => other.driverId !== pin.driverId || other.repository !== pin.repository
                || other.tag !== pin.tag || other.aurVersion !== pin.aurVersion
                || other.aurRevision !== pin.aurRevision)) {
            return '';
        }
        const version = typeof pin.aurVersion === 'string' && /^(\d+\.\d+\.\d+)-[1-9]\d*$/.exec(pin.aurVersion);
        if (pin.driverId !== id || !version || pin.tag !== 'v' + version[1]
                || pin.repository !== 'open-audioctl/' + (id ? 'driver-' + id : 'daemon')
                || typeof pin.aurRevision !== 'string' || !/^[a-f0-9]{40}$/.test(pin.aurRevision)) {
            return '';
        }
        pins.push(pin);
    }

    // Clone and verify every immutable input before executing any PKGBUILD.
    const script = `set -eu
fail() { echo "open-audioctl: $*" >&2; exit 1; }
command -v git >/dev/null && command -v makepkg >/dev/null && command -v awk >/dev/null ||
    fail "Install git and makepkg (base-devel), then retry."
umask 077
dir=$(mktemp -d /tmp/open-audioctl-aur.XXXXXXXXXX)
cleanup() { rm -rf -- "$dir"; }
trap cleanup EXIT
trap "exit 1" HUP INT TERM
fetch() {
    package=$1
    revision=$2
    expected=$3
    git clone --quiet --no-checkout -- "https://aur.archlinux.org/$package.git" "$dir/$package" ||
        fail "Cannot download the pinned AUR recipe for $package."
    git -C "$dir/$package" checkout --quiet --detach "$revision" || fail "Pinned AUR revision is unavailable for $package."
    [ "$(git -C "$dir/$package" rev-parse HEAD)" = "$revision" ] || fail "Wrong AUR revision for $package."
    actual=$(awk -F ' = ' -v package="$package" '
        { sub(/^[[:space:]]+/, "", $1) }
        $1 == "pkgbase" { base = $2 }
        $1 == "pkgver" { version = $2 }
        $1 == "pkgrel" { release = $2 }
        END { if (base == package && version != "" && release ~ /^[1-9][0-9]*$/) print version "-" release }
    ' "$dir/$package/.SRCINFO")
    [ "$actual" = "$expected" ] || fail "AUR version for $package is $actual, expected $expected; review the updated release plan."
}
${pins.map(pin => `fetch "${pin.package}" "${pin.aurRevision}" "${pin.aurVersion}"`).join("\n")}
${pins.map(pin => `(cd "$dir/${pin.package}" && makepkg -si)`).join("\n")}`;
    return "sh -c '" + script.replace(/'/g, "'\\''") + "'";
}

function plan(environment, record) {
    const result = {
        driverId: '', packages: [], source: 'manual', url: 'https://github.com/open-audioctl/daemon',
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
        if (environment.git !== true || environment.makepkg !== true) {
            return stop('no_helper');
        }
        result.source = 'aur';
        result.command = _aurCommand(packages);
        if (!result.command) {
            return stop('missing_pin');
        }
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
