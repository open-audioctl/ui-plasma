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
                readonly property bool isError: false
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
        const client = createTemporaryObject(clientComponent, testCase);
        client.handleDevicePathsUpdated([path]);
        client.applySnapshot({device: {id: "a"}}, path);
        client.setControl("a", "mode", "ambient", true, false);
        verify(client.busy);
        return client;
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
