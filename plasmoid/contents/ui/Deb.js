.pragma library
.import "Release.js" as Release

const _distributions = ["debian:13", "ubuntu:24.04", "ubuntu:26.04"];
const _drivers = ["razer", "sony", "soundcore", "technics", "fifine"];
const _base = "open-audioctl";

function supports(distribution) {
    return _distributions.includes(distribution);
}

// Release is part of the client. A model or bus reply can only select a name.
function _pin(name, distribution) {
    const id = name === _base ? "" : _drivers.find(driver => name === _base + "-driver-" + driver);
    if (id === undefined) {
        return null;
    }
    const matches = Release.PACKAGES.filter(p => p && p.package === name &&
        Array.isArray(p.distributions) && p.distributions.includes(distribution));
    if (matches.length !== 1) {
        return null;
    }
    const pin = matches[0];
    const version = typeof pin.version === "string" && /^(\d+\.\d+\.\d+)-[1-9]\d*$/.exec(pin.version);
    if (pin.driverId !== id || pin.repository !== "open-audioctl/" + (id ? "driver-" + id : "daemon") ||
            !version || pin.tag !== "v" + version[1] || pin.architecture !== "amd64" ||
            pin.file !== name + "_" + pin.version + "_amd64.deb" ||
            typeof pin.sha256 !== "string" || !/^[a-f0-9]{64}$/.test(pin.sha256) ||
            !pin.distributions.every(supports)) {
        return null;
    }
    return pin;
}

function command(packages, distribution) {
    if (!supports(distribution) || !Array.isArray(Release.PACKAGES) ||
            !Array.isArray(packages) || packages.length < 1 || packages.length > 2 ||
            (packages.length === 2 && (!packages.includes(_base) || packages[0] === packages[1]))) {
        return "";
    }
    const pins = [];
    for (const name of packages) {
        const pin = _pin(name, distribution);
        if (!pin) {
            return "";
        }
        pins.push(pin);
    }

    // No implicit redirects. Only GitHub's HTTPS release asset hosts may receive
    // a second request. Keep the signed URL a single opaque curl argument.
    const script = `set -eu
fail() { echo "open-audioctl: $*" >&2; exit 1; }
command -v curl >/dev/null && [ -s /etc/ssl/certs/ca-certificates.crt ] ||
    fail "Install curl and ca-certificates with your system package manager, then retry."
[ "$(dpkg --print-architecture)" = amd64 ] || fail "This release requires amd64."
os=/etc/os-release
[ -r "$os" ] || os=/usr/lib/os-release
release=$(awk -F= '/^(ID|VERSION_ID)=/ {gsub(/[\\042\\047]/,"",$2); v[$1]=$2} END {print v["ID"] ":" v["VERSION_ID"]}' "$os")
[ "$release" = "${distribution}" ] || fail "This command requires ${distribution}."
umask 077
dir=$(mktemp -d /tmp/open-audioctl.XXXXXXXXXX)
cleanup() { rm -rf -- "$dir"; }
trap cleanup EXIT
trap "exit 1" HUP INT TERM
cd "$dir"
request() {
    curl -q --globoff --proto =https --fail --silent --show-error --connect-timeout 10 --max-time 120 \\
        --max-filesize 67108864 --output "$1" --write-out "%{http_code}:%{redirect_url}" -- "$2"
}
fetch() {
    reply=$(request "$1" "$2") || fail "Download failed for $1"
    case "$reply" in
        200:) return ;;
        30[1278]:https://release-assets.githubusercontent.com/*|30[1278]:https://objects.githubusercontent.com/*)
            rm -f -- "$1"
            reply=$(request "$1" "\${reply#*:}") || fail "Download failed for $1"
            [ "$reply" = 200: ] || fail "Unexpected release asset response for $1" ;;
        *) fail "Unexpected response or unsafe redirect for $1" ;;
    esac
}
verify() {
    [ "$(dpkg-deb -f "$1" Package)" = "$2" ] &&
    [ "$(dpkg-deb -f "$1" Version)" = "$3" ] &&
    [ "$(dpkg-deb -f "$1" Architecture)" = amd64 ] || fail "Wrong package, version or architecture for $1"
    if current=$(dpkg-query -W -f='\${Version}' -- "$2" 2>/dev/null); then
        dpkg --compare-versions "$current" le "$3" || fail "Refusing to downgrade $2 from $current to $3"
    else
        [ "$?" -eq 1 ] || fail "Cannot read installed version of $2"
    fi
}
${pins.map(p => `fetch "${p.file}" "https://github.com/${p.repository}/releases/download/${p.tag}/${p.file}"`).join("\n")}
printf '%s\\n' ${pins.map(p => `"${p.sha256}  ${p.file}"`).join(" ")} | sha256sum --check - || fail "Release integrity check failed."
${pins.map(p => `verify "${p.file}" "${p.package}" "${p.version}"`).join("\n")}
set -- --no-install-recommends --no-install-suggests --no-remove ${pins.map(p => `"./${p.file}"`).join(" ")}
LC_ALL=C apt-get --simulate install "$@" || fail "Cannot resolve dependencies. Check package sources and retry."
sudo apt install "$@"`;
    // One command even when pasted. The child owns its traps and working directory.
    return "sh -c '" + script.replace(/'/g, "'\\''") + "'";
}
