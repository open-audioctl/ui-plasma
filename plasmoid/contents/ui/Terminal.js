.pragma library
.import "Release.js" as Release

function quote(value) {
    return "'" + value.replace(/'/g, "'\\''") + "'";
}

function shellCommand(argv) {
    return argv.map(quote).join(" ");
}

// Only the approved command produced by Transactions.plan enters this wrapper.
// A detached terminal can exit immediately, so the child records its own result.
function transaction(plan) {
    const id = plan.driverId || "base";
    if (!plan.command || plan.error || !Release.PACKAGES.some(p => (p.driverId || "base") === id)) {
        return "";
    }
    const script = `set -eu
umask 077
dir="\${XDG_RUNTIME_DIR:?}/open-audioctl-install"
mkdir -p -- "$dir"
exec 9>"$dir/lock"
flock -n 9 || { echo 'An installation is already running.'; exit 75; }
result() {
    code=$?
    trap - EXIT HUP INT TERM
    printf '%s\\t%s\\t%s\\n' ${quote(id)} "$code" "$(date +%s)" > "$dir/result.$$"
    mv -f -- "$dir/result.$$" "$dir/result"
    exec 9>&-
    if [ "$code" -ne 0 ] && [ -t 0 ]; then
        printf '\\nInstallation failed or cancelled (%s). Press Enter to close.\\n' "$code"
        read -r answer || :
    fi
    exit "$code"
}
trap result EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
${plan.command}`;
    return script;
}

function launch(plan) {
    const script = transaction(plan);
    if (!script) {
        return [];
    }
    const child = ["sh", "-c", script];
    switch (plan.terminal) {
    case "konsole":
        return ["konsole", "--separate", "-e"].concat(child);
    case "gnome-terminal":
        return ["gnome-terminal", "--"].concat(child);
    case "alacritty":
    case "xterm":
        return [plan.terminal, "-e"].concat(child);
    case "kitty":
    case "foot":
    case "xdg-terminal-exec":
        return [plan.terminal].concat(child);
    default:
        return [];
    }
}
