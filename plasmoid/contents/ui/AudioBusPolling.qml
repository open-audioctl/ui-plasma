pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: adapter
    required property AudioBus bus

    Timer {
        id: poll
        interval: 1000
        repeat: true
        running: adapter.bus.watching
        onTriggered: adapter.bus.checkOwner(function () {
            if (adapter.bus.watching) {
                adapter.bus.managerChanged();
                if (adapter.bus.recommendationsActive) {
                    adapter.bus.recommendationsChanged();
                }
            }
        })
    }

    Instantiator {
        model: adapter.bus.devicePaths
        delegate: Timer {
            id: device
            required property string modelData
            property string previous: ""
            property var pending: null

            interval: poll.interval
            running: adapter.bus.watching
            repeat: true
            Component.onCompleted: readRevision()
            onTriggered: readRevision()

            function readRevision() {
                if (pending || !adapter.bus.watching) {
                    return;
                }
                pending = adapter.bus.getAll(modelData, adapter.bus.deviceInterface);
                if (pending.isFinished) {
                    received();
                } else {
                    pending.finished.connect(received);
                }
            }

            // Device1.Revision advances for both overview and section changes.
            // DeviceClient also rereads the displayed section after an overview.
            function received() {
                const reply = pending;
                pending = null;
                if (reply.isError || !adapter.bus.watching) {
                    return;
                }
                const props = reply.value;
                const state = [props.Revision, props.Connected, props.Writable, props.AssetId].join(":");
                if (previous && state !== previous) {
                    adapter.bus.overviewChanged(modelData);
                }
                previous = state;
            }
        }
    }
}
