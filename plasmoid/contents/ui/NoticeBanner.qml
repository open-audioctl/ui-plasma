pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import "ListUtil.js" as ListUtil

Kirigami.InlineMessage {
    id: banner

    required property var notice
    property bool busy: false

    signal sectionRequested(string sectionId)
    signal actionTriggered(string actionId, var confirmPrompt)

    function severityToMessageType(sev) {
        switch (String(sev || "info")) {
        case "positive":
            return Kirigami.MessageType.Positive;
        case "warning":
            return Kirigami.MessageType.Warning;
        case "error":
            return Kirigami.MessageType.Error;
        default:
            return Kirigami.MessageType.Information;
        }
    }

    objectName: notice && notice.id ? ("notice-" + notice.id) : "notice-banner"
    visible: Boolean(notice && notice.text)
    type: severityToMessageType(notice ? notice.severity : "info")
    text: notice && notice.text ? String(notice.text) : ""

    Instantiator {
        id: actionBuilder
        model: ListUtil.toList(banner.notice ? banner.notice.actions : null)

        delegate: Kirigami.Action {
            id: noticeAction
            required property var modelData
            required property int index

            objectName: noticeAction.modelData.sectionId
                ? ("notice-section-action-" + noticeAction.modelData.sectionId)
                : ("notice-invoke-action-" + (noticeAction.modelData.actionId || noticeAction.index))
            text: String(noticeAction.modelData.label || "")
            icon.name: noticeAction.modelData.icon ? String(noticeAction.modelData.icon) : ""
            enabled: noticeAction.modelData.sectionId ? true : !banner.busy

            onTriggered: {
                if (noticeAction.modelData.sectionId) {
                    banner.sectionRequested(String(noticeAction.modelData.sectionId));
                } else if (noticeAction.modelData.actionId) {
                    banner.actionTriggered(String(noticeAction.modelData.actionId), noticeAction.modelData.confirm || null);
                }
            }
        }

        onObjectAdded: function (index, object) {
            const next = [];
            for (let i = 0; i < banner.actions.length; ++i) {
                next.push(banner.actions[i]);
            }
            next.splice(index, 0, object);
            banner.actions = next;
        }

        onObjectRemoved: function (_index, object) {
            const next = [];
            for (let i = 0; i < banner.actions.length; ++i) {
                if (banner.actions[i] !== object) {
                    next.push(banner.actions[i]);
                }
            }
            banner.actions = next;
        }
    }
}
