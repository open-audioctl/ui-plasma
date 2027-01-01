.pragma library

// A fixed command shared by Plasma's string API and Quickshell's sh -c.
// Output contains only USB IDs, interface and physical port, never the serial.
const command = `timeout 1s sh -c '
count=0
for event in /sys/class/hidraw/hidraw*/device/uevent; do
    [ -r "$event" ] || continue
    count=$((count+1))
    [ "$count" -le 128 ] || exit 2
    hid=
    while IFS= read -r line; do
        case "$line" in HID_ID=0003:*) hid=\${line#HID_ID=0003:}; break;; esac
    done < "$event"
    [ -n "$hid" ] || continue
    dir=$(readlink -f "\${event%/uevent}") || continue
    interface=-
    for level in 1 2 3 4 5 6; do
        if [ -r "$dir/bInterfaceNumber" ]; then
            read -r interface < "$dir/bInterfaceNumber" || break
        fi
        if [ -r "$dir/idVendor" ] && [ -r "$dir/idProduct" ]; then
            read -r vendor < "$dir/idVendor" || break
            read -r product < "$dir/idProduct" || break
            printf "%s %s %s %s %s\\n" "$hid" "$vendor" "$product" "$interface" "\${dir##*/}"
            break
        fi
        dir=\${dir%/*}
    done
done'`;

function candidates(stdout) {
    if (typeof stdout !== "string" || stdout.length > 16384) {
        return [];
    }
    const result = [];
    for (const line of stdout.split("\n")) {
        const parts = /^0000([0-9a-f]{4}):0000([0-9a-f]{4}) ([0-9a-f]{4}) ([0-9a-f]{4}) ([0-9a-f]{2}|-) ([0-9]+-[0-9]+(?:\.[0-9]+)*)$/i.exec(line);
        if (!parts || parts[1].toLowerCase() !== parts[3].toLowerCase() || parts[2].toLowerCase() !== parts[4].toLowerCase()) {
            continue;
        }
        result.push({
            endpointId: "usb:" + parts[6] + ":" + parts[5],
            transport: {
                kind: "usb_hid",
                vid: parseInt(parts[1], 16),
                pid: parseInt(parts[2], 16),
                interfaceNumber: parts[5] === "-" ? undefined : parseInt(parts[5], 16),
                sysfsPort: parts[6]
            }
        });
    }
    return result;
}
