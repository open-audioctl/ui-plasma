.pragma library

const drivers = ['razer', 'sony', 'soundcore', 'technics', 'fifine'];
const packages = ['open-audioctl'].concat(drivers.map(id => 'open-audioctl-driver-' + id));
const terminals = ['konsole', 'foot', 'kitty', 'alacritty', 'gnome-terminal', 'xterm', 'xdg-terminal-exec'];

// Only the fixed probe below is executed. Values printed by the probe stay data.
const probe = `
export LC_ALL=C

os_release=/etc/os-release
[ -r "$os_release" ] || os_release=/usr/lib/os-release
release=$(head -c 8192 "$os_release" | awk '
    /^(ID|ID_LIKE|VERSION_ID)=/ {
        key = substr($0, 1, index($0, "=") - 1)
        value = substr($0, index($0, "=") + 1)
        quote = substr(value, 1, 1)
        if ((quote == "\\042" || quote == "\\047") && substr(value, length(value)) == quote)
            value = substr(value, 2, length(value) - 2)
        if (value ~ /^[a-z0-9._ -]+$/ && length(value) <= 128)
            fields[key] = value
    }
    END { print fields["ID"] ":" fields["VERSION_ID"] ":" fields["ID_LIKE"] }
')
id=$(printf '%s' "$release" | cut -d: -f1)
version=$(printf '%s' "$release" | cut -d: -f2)
like=$(printf '%s' "$release" | cut -d: -f3)
arch=$(uname -m)
family=unsupported
distribution=
manager=

has() { command -v "$1" >/dev/null 2>&1; }
arch_manager() { [ -d /var/lib/pacman/local ] && has pacman; }
deb_manager() { [ -f /var/lib/dpkg/status ] && has dpkg && has dpkg-query && has apt; }

case "$id" in
    arch|cachyos|omarchy) arch_manager && manager=arch ;;
    debian|ubuntu) deb_manager && manager=deb ;;
    *)
        for parent in $like; do
            case "$parent" in
                arch) if arch_manager; then manager=arch; break; fi ;;
                debian|ubuntu) if deb_manager; then manager=deb; break; fi ;;
            esac
        done
        ;;
esac

writable_mount() {
    options=$(findmnt -rn -o OPTIONS -T "$1") || return 1
    case ",$options," in
        *,ro,*) return 1 ;;
        *,rw,*) return 0 ;;
        *) return 1 ;;
    esac
}

printf 'environment\\t1\\n'
case "$manager" in
    arch) distribution=arch; package_db=/var/lib/pacman/local ;;
    deb)
        [ -z "$version" ] || distribution="$id:$version"
        native_arch=$(dpkg --print-architecture) && [ -n "$native_arch" ] && arch=$native_arch
        package_db=/var/lib/dpkg
        ;;
esac
if [ -n "$manager" ] && [ -n "$distribution" ] && [ ! -e /run/ostree-booted ] &&
    writable_mount /etc && writable_mount /usr && writable_mount "$package_db"; then
    family=$manager
fi
printf 'platform\\t%s\\t%s\\t%s\\n' "$family" "$distribution" "$arch"

for tool in git makepkg; do
    if has "$tool"; then printf '%s\\t1\\n' "$tool"; fi
done
for terminal in ${terminals.join(' ')}; do
    if has "$terminal"; then printf 'terminal\\t%s\\n' "$terminal"; break; fi
done

for package in ${packages.join(' ')}; do
    case "$manager" in
        arch)
            entry=$(pacman -Q -- "$package") || continue
            version=$(printf '%s\\n' "$entry" | awk -v package="$package" '$1 == package && NF == 2 { print $2 }')
            ;;
        deb)
            entry=$(dpkg-query -W -f='${'${db:Status-Status} ${Version}'}' -- "$package") || continue
            case "$entry" in
                'installed '*) version=$(printf '%s\\n' "$entry" | cut -d ' ' -f2) ;;
                *) continue ;;
            esac
            ;;
        *) break ;;
    esac
    case "$version" in
        ''|*[!0-9A-Za-z.+_~:-]*) continue ;;
    esac
    [ "$(printf '%s' "$version" | wc -c)" -le 128 ] && printf 'installed\\t%s\\t%s\\n' "$package" "$version"
done

plasmoid=plasma/plasmoids/io.github.open_audioctl.plasma/metadata.json
user_data=$XDG_DATA_HOME
case "$user_data" in
    /*) ;;
    *) case "$HOME" in /*) user_data="$HOME/.local/share" ;; *) user_data= ;; esac ;;
esac
source=none
if [ -n "$user_data" ] && [ -f "$user_data/$plasmoid" ]; then source=user; fi
system_data=$XDG_DATA_DIRS
[ -n "$system_data" ] || system_data=/usr/local/share:/usr/share
IFS=:
set -f
for directory in $system_data; do
    case "$directory" in /*) ;; *) continue ;; esac
    if [ "$directory" != "$user_data" ] && [ -f "$directory/$plasmoid" ]; then
        if [ "$source" = user ]; then source=both; else source=system; fi
        break
    fi
done
unset IFS
printf 'source\\t%s\\n' "$source"

case "$XDG_RUNTIME_DIR" in
    /*) state="$XDG_RUNTIME_DIR/open-audioctl-install" ;;
    *) exit 0 ;;
esac
[ -d "$state" ] && [ ! -L "$state" ] || exit 0
if [ -f "$state/lock" ] && [ ! -L "$state/lock" ]; then
    (flock -n -E 42 9) 9<"$state/lock"
    if [ "$?" -eq 42 ]; then printf 'running\\t1\\n'; fi
fi
if [ -f "$state/result" ] && [ ! -L "$state/result" ]; then
    head -c 128 "$state/result" | awk -F '\\t' '
        NR == 1 && NF == 3 && $1 ~ /^(base|razer|sony|soundcore|technics|fifine)$/ &&
            $2 ~ /^[0-9]{1,3}$/ && $2 <= 255 && $3 ~ /^[0-9]{1,16}$/ { result = $0 }
        END { if (NR == 1 && result != "") print "last\\t" result }
    '
fi
`;

// Executable DataSource and Quickshell receive the same POSIX shell script.
const inspectCommand = "reply=$(timeout -k 1s 3s sh -c '" + probe.replace(/'/g, "'\\''") +
    "' 2>/dev/null) && printf '%s\\n' \"$reply\"";

function parse(stdout) {
    const result = {
        family: 'unsupported', distribution: '', architecture: '', git: false, makepkg: false,
        terminal: '', installed: {}, running: false, last: null, source: 'none',
    };
    if (typeof stdout !== 'string' || stdout.length > 8192) return result;
    const lines = stdout.split('\n');
    if (lines.shift() !== 'environment\t1') return result;

    for (const line of lines) {
        const [key, value, extra, detail, ...rest] = line.split('\t');
        const single = extra === undefined;
        switch (key) {
            case 'platform':
                if (rest.length || !['arch', 'deb', 'unsupported'].includes(value) ||
                    !/^[a-z0-9_][a-z0-9_-]{0,31}$/.test(detail || '')) break;
                if (value === 'arch' && extra !== 'arch') break;
                if (value === 'deb' && !/^[a-z0-9][a-z0-9._-]{0,63}:[a-z0-9][a-z0-9._-]{0,63}$/.test(extra || '')) break;
                if (value === 'unsupported' && extra && extra !== 'arch' &&
                    !/^[a-z0-9][a-z0-9._-]{0,63}:[a-z0-9][a-z0-9._-]{0,63}$/.test(extra)) break;
                result.family = value;
                result.distribution = extra || '';
                result.architecture = detail;
                break;
            case 'git':
            case 'makepkg':
            case 'running':
                if (single && value === '1') result[key] = true;
                break;
            case 'terminal':
                if (single && terminals.includes(value)) result.terminal = value;
                break;
            case 'installed':
                if (detail === undefined && packages.includes(value) && /^[0-9A-Za-z.+_~:-]{1,128}$/.test(extra || ''))
                    result.installed[value] = extra;
                break;
            case 'last':
                if (!rest.length && (value === 'base' || drivers.includes(value)) &&
                    /^[0-9]{1,3}$/.test(extra || '') && Number(extra) <= 255 &&
                    /^[0-9]{1,16}$/.test(detail || '') && Number.isSafeInteger(Number(detail)) && Number(detail) > 0) {
                    result.last = { driverId: value, code: Number(extra), time: Number(detail) };
                }
                break;
            case 'source':
                if (single && ['user', 'system', 'both', 'none'].includes(value)) result.source = value;
                break;
        }
    }
    return result;
}
