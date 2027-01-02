pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "Recommendations.js" as Rules
import "SupportText.js" as Texts

ColumnLayout {
    id: root

    property InstallController installer: null
    property bool settingsMode: false
    readonly property var support: installer?.source?.support ?? null
    readonly property var cards: {
        if (!installer || !support?.active) {
            return [];
        }
        return support.offers.filter(record => {
            if (settingsMode) {
                return record.state === "bound" && Boolean(installer.proposal(record)?.command);
            }
            return record.state !== "bound" || !installer.hasOverview(record);
        });
    }
    readonly property bool problem: support?.status === "failed"
    readonly property bool detached: Boolean(installer && (installer.busy || installer.phase === "failed" || installer.phase === "waiting")
        && !cards.some(record => record.driverId === installer.target))
    readonly property bool hasOffers: cards.length > 0 || problem || detached
    property string focusedModel: ""
    signal hideModel(string modelId)
    signal helperChosen(string helper)
    signal focusModel(string modelId)
    spacing: 6

    function updateFocus() {
        if (focusedModel && !cards.some(record => record.modelId === focusedModel)) {
            const previous = focusedModel;
            focusedModel = "";
            if (support?.records.some(record => record.modelId === previous && record.state === "bound" && installer.hasOverview(record))) {
                focusModel(previous);
            }
        }
    }
    onCardsChanged: updateFocus()

    component Body: Controls.Label {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }
    component Action: Controls.Button {
        id: action
        focusPolicy: Qt.StrongFocus
        Accessible.name: text
        implicitWidth: Math.min(Math.max(60, label.implicitWidth + leftPadding + rightPadding + 8), parent?.width ?? 300)
        contentItem: Controls.Label {
            id: label
            text: action.text
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            color: action.palette.buttonText
        }
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
    }

    component Offer: FocusScope {
        id: offer
        required property var record
        readonly property string modelId: record?.modelId || ""
        readonly property var modelInfo: Rules.model(modelId)
        readonly property bool selected: root.installer?.target === (record?.driverId || "base")
        readonly property bool confirming: selected && root.installer?.phase === "confirm"
        readonly property var proposal: confirming ? root.installer.transaction : root.installer?.proposal(record)
        readonly property string issue: selected && root.installer?.error ? root.installer.error : (proposal?.error || "")
        readonly property bool awaiting: record?.state === "bound" && !root.settingsMode
        readonly property bool working: selected && root.installer?.busy
        readonly property string buttonLabel: {
            if (!record) {
                return Texts.t(root.installer?.environment?.installed?.["open-audioctl"] ? "update" : "installBase");
            }
            if (record.state === "bound" || record.reason === "base_outdated") {
                return Texts.t("update");
            }
            return Texts.t(proposal?.packages?.includes("open-audioctl") ? "installComponents" : "installDriver");
        }
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        implicitHeight: content.implicitHeight + 20
        objectName: "driver-offer-" + modelId
        onActiveFocusChanged: {
            if (activeFocus) {
                root.focusedModel = modelId;
            } else if (root.focusedModel === modelId && root.cards.some(item => item.modelId === modelId)) {
                root.focusedModel = "";
            }
        }
        Keys.onEscapePressed: event => {
            if (confirming) {
                root.installer.dismiss();
                install.forceActiveFocus();
            } else {
                event.accepted = false;
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: 7
            color: Qt.alpha(title.palette.highlight, 0.075)
            border.color: offer.activeFocus ? title.palette.highlight : Qt.alpha(title.palette.text, 0.18)
        }
        ColumnLayout {
            id: content
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 10 }
            spacing: 5
            Body {
                id: title
                font.bold: true
                text: offer.modelInfo?.displayName || "open-audioctl"
                Accessible.role: Accessible.Heading
            }
            Body {
                visible: offer.record?.role === "dongle"
                text: Texts.t("receiver")
            }
            Body {
                visible: !!offer.record && !offer.confirming && !offer.working && !offer.awaiting && !offer.issue
                text: Texts.t(offer.modelInfo?.capabilities.includes("equalizer") ? "noiseEq"
                    : offer.modelInfo?.capabilities.includes("microphoneGain") ? "micGain"
                    : offer.modelInfo?.capabilities.includes("lighting") ? "lighting" : "diagnostics")
            }
            Body {
                visible: offer.working || offer.awaiting || !!offer.issue || !offer.proposal
                text: Texts.t(offer.working ? root.installer.phase : offer.awaiting ? "recheck" : offer.issue || "checking")
            }
            Body {
                visible: offer.confirming && Boolean(offer.proposal?.command)
                text: Texts.t("components") + " · " + (offer.proposal?.packages || []).join(", ")
                    + "\n" + Texts.t("source") + " · " + (offer.proposal?.source === "aur" ? "AUR · " + offer.proposal.helper : "GitHub Releases · SHA-256")
                    + "\n" + Texts.t("packageHint") + " " + Texts.t("confirmInstall")
            }
            RowLayout {
                visible: offer.confirming && root.installer?.bothHelpers && offer.proposal?.source === "aur"
                Body { text: Texts.t("helper") }
                Controls.ComboBox {
                    model: ["paru", "yay"]
                    currentIndex: offer.proposal?.helper === "yay" ? 1 : 0
                    Accessible.name: Texts.t("helper")
                    onActivated: root.helperChosen(currentText)
                }
            }
            Body {
                visible: offer.confirming && !offer.proposal?.terminal && Boolean(offer.proposal?.command)
                text: Texts.t("noTerminal")
            }
            Flow {
                id: buttons
                spacing: 5
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Action {
                    id: install
                    objectName: "offer-install-" + offer.modelId
                    visible: !offer.working && !offer.awaiting && !offer.confirming && Boolean(offer.proposal?.command)
                    text: offer.buttonLabel
                    enabled: !root.installer?.busy
                    onClicked: {
                        root.installer.prepare(offer.record);
                        if (open.visible) {
                            open.forceActiveFocus();
                        } else {
                            copy.forceActiveFocus();
                        }
                    }
                }
                Action {
                    id: open
                    objectName: "offer-confirm-" + offer.modelId
                    text: Texts.t("openTerminal")
                    visible: offer.confirming && !!offer.proposal?.terminal && Boolean(offer.proposal?.command)
                    onClicked: {
                        offer.forceActiveFocus();
                        root.installer.confirm();
                    }
                }
                Action {
                    id: copy
                    objectName: "offer-copy-" + offer.modelId
                    property bool copied: false
                    visible: (offer.confirming || offer.issue === "terminal_failed") && Boolean(offer.proposal?.command)
                    text: Texts.t(copied ? "copied" : "copyCommand")
                    onVisibleChanged: copied = false
                    onClicked: {
                        clipboard.text = offer.proposal.command;
                        clipboard.selectAll();
                        clipboard.copy();
                        copied = true;
                    }
                    TextEdit { id: clipboard; visible: false; textFormat: TextEdit.PlainText }
                }
                Action {
                    text: Texts.t("cancel")
                    visible: offer.confirming
                    onClicked: {
                        root.installer.dismiss();
                        install.forceActiveFocus();
                    }
                }
                Action {
                    text: Texts.t("manual")
                    visible: ["no_helper", "unsupported_system", "unsupported_architecture", "missing_pin"].includes(offer.issue)
                    onClicked: Qt.openUrlExternally(offer.proposal.url)
                }
                Action {
                    text: Texts.t("checkAgain")
                    visible: (offer.awaiting || !!offer.issue) && !offer.working && !offer.confirming && !offer.proposal?.command
                    enabled: !root.installer?.busy
                    onClicked: root.installer.retry()
                }
                Action {
                    objectName: "offer-later-" + offer.modelId
                    text: Texts.t("later")
                    visible: !!offer.record && !root.settingsMode && !offer.working && !offer.confirming
                    onClicked: root.support.defer(offer.modelId)
                }
                Action {
                    objectName: "offer-hide-" + offer.modelId
                    text: Texts.t("hide")
                    flat: true
                    visible: !!offer.record && !root.settingsMode && !offer.working && !offer.confirming
                    onClicked: root.hideModel(offer.modelId)
                }
            }
        }
    }

    Repeater {
        model: root.cards
        delegate: Offer {
            required property var modelData
            record: modelData
        }
    }
    Loader {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        active: root.settingsMode && !!root.installer
        visible: active
        sourceComponent: Offer { record: null }
    }
    Body {
        visible: root.settingsMode && ["both", "user", "system"].includes(root.installer?.sourceLocation)
        text: visible ? Texts.t(root.installer.sourceLocation) : ""
    }
    Body {
        visible: root.problem || root.detached
        text: Texts.t(root.problem ? "activation_required" : root.installer?.error || root.installer?.phase || "checking")
    }
    Action {
        visible: (root.problem || root.detached) && !root.installer?.busy
        text: Texts.t("checkAgain")
        onClicked: root.installer.retry()
    }
}
