pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../contents/ui"

TestCase {
    id: testCase
    name: "RecommendationSource"

    Component {
        id: replyComponent
        QtObject {
            property bool isFinished: false
            property bool isError: false
            property var error: null
            property string value: ""
            signal finished()

            function complete(revision) {
                value = JSON.stringify({schemaVersion: 1, revision, ready: true, recommendations: []});
                isFinished = true;
                finished();
            }
        }
    }

    Component {
        id: sourceComponent
        RecommendationSource {
            bus: AudioBus {
                active: false
                devicePaths: []
                owner: ":1.10"
                property var replies: []

                function checkOwner(ready) {
                    if (ready) {
                        ready();
                    }
                }

                function call(path, iface, member, args) {
                    const reply = replyComponent.createObject(this);
                    replies = replies.concat(reply);
                    return reply;
                }
            }
        }
    }

    function openSource() {
        const source = createTemporaryObject(sourceComponent, testCase);
        source.active = true;
        tryVerify(() => source.bus.replies.length === 1);
        return source;
    }

    function test_replaced_owner_starts_new_revision_sequence() {
        const source = openSource();
        source.bus.replies[0].complete(7);
        compare(source.support.revision, 7);
        source.bus.recommendationsChanged();
        tryVerify(() => source.bus.replies.length === 2);
        source.bus.setOwner(":1.11");
        tryVerify(() => source.bus.replies.length === 3);
        source.bus.replies[2].complete(1);
        source.bus.replies[1].complete(8);
        compare(source.support.status, "ready");
        compare(source.support.revision, 1);
    }

    function test_reopen_discards_unfinished_read() {
        const source = openSource();
        source.active = false;
        source.active = true;
        source.bus.replies[0].complete(2);
        compare(source.support.status, "checking");
        tryVerify(() => source.bus.replies.length === 2);
        source.bus.replies[1].complete(3);
        compare(source.support.revision, 3);
    }

    function test_signal_during_snapshot_requires_fresh_read() {
        const source = openSource();
        source.bus.recommendationsChanged();
        source.bus.recommendationsChanged();
        source.bus.replies[0].complete(1);
        tryVerify(() => source.bus.replies.length === 2);
        source.bus.replies[1].complete(2);
        compare(source.support.revision, 2);
    }

    function test_closed_popup_ignores_late_reply() {
        const source = openSource();
        source.active = false;
        source.bus.replies[0].complete(2);
        compare(source.support.status, "checking");
        compare(source.support.revision, -1);
    }

    function test_disappearing_owner_does_not_offer_base_installation() {
        const source = openSource();
        const reply = source.bus.replies[0];
        reply.isError = true;
        reply.error = {name: "org.freedesktop.DBus.Error.ServiceUnknown"};
        reply.complete(0);
        compare(source.support.status, "failed");
        compare(source.support.records, []);
    }
}
