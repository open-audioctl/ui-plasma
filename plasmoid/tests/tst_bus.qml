import QtQuick
import QtTest
import "../contents/ui"

TestCase {
    id: testCase
    name: "AudioBusSessions"
    readonly property string path: "/io/github/open_audioctl/devices/a"

    Component {
        id: clientComponent

        DeviceClient {
            property var closed: []
            property QtObject writeReply: QtObject {
                property bool isFinished: false
                property var error: null
                readonly property bool isError: error !== null
                readonly property string value: '{"device":{"id":"a"}}'
                signal finished()
            }

            function callDeviceMethod(path, member, payload) {
                if (member === "CloseSession") {
                    closed = closed.concat(path);
                    return null;
                }
                return writeReply;
            }
        }
    }

    function beginWrite() {
        const client = createTemporaryObject(clientComponent, testCase, { active: true });
        client.handleDevicePathsUpdated([path]);
        client.applySnapshot({device: {id: "a"}}, path);
        client.setControl("a", "mode", "ambient", true, false);
        verify(client.busy);
        return client;
    }

    function test_disconnected_device_is_quiet_data() {
        return [
            {tag: "driver", name: "io.github.open_audioctl.Error.UNKNOWN_DEVICE"},
            {tag: "object", name: "org.freedesktop.DBus.Error.UnknownObject"}
        ];
    }

    function test_disconnected_device_is_quiet(data) {
        const client = beginWrite();
        client.writeReply.error = {name: data.name, message: "disconnected"};
        client.writeReply.finished();
        compare(client.busy, false);
        compare(client.errorText, "");
    }

    function test_transport_error_follows_device_lifetime() {
        const client = beginWrite();
        client.writeReply.error = {name: "io.github.open_audioctl.Error.TRANSPORT_ERROR", message: "link failure"};
        client.writeReply.finished();
        compare(client.errorText, "link failure");
        client.handleDevicePathsUpdated([path, path + "2"]);
        compare(client.errorText, "link failure");
        client.handleDevicePathsUpdated([path + "2"]);
        compare(client.errorText, "");
    }

    function test_old_failure_cannot_follow_reconnected_device() {
        const client = beginWrite();
        client.handleDevicePathsUpdated([]);
        client.handleDevicePathsUpdated([path]);
        client.markSessionOpened(path);
        client.writeReply.error = {name: "io.github.open_audioctl.Error.TRANSPORT_ERROR", message: "old failure"};
        client.writeReply.finished();
        compare(client.busy, false);
        compare(client.errorText, "");
    }

    function test_close_before_write_completes() {
        const client = beginWrite();
        client.bumpGeneration();
        client.closeAllOpenedSessions();
        client.writeReply.finished();
        compare(client.closed, [path]);
        compare(client.busy, false);
    }

    function test_removed_device_releases_session() {
        const client = beginWrite();
        client.handleDevicePathsUpdated([]);
        client.writeReply.finished();
        client.closeAllOpenedSessions();
        compare(client.closed, [path]);
        compare(client.overviews, []);
        compare(client.deviceIdToPath.a, undefined);
    }
}
