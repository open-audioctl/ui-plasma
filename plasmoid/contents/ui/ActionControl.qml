pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "I18n.js" as I18n
import "ListUtil.js" as ListUtil

ColumnLayout {
    id: actionControl

    required property var control
    property bool isWritable: false
    property bool suppressEmit: false
    property string resolvedLabel: ""
    property string descriptionText: ""
    property string selectedActionOption: ""
    property string selectedLocalFile: ""
    property string lastControlId: ""
    property ShellTranslations translations: null

    signal actionTriggered(string actionId, var args, var confirmPrompt, bool expectsReconnect)

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    readonly property bool isAction: Boolean(control && String(control.kind || "") === "action")
    readonly property var actionOptions: isAction ? ListUtil.toList(control ? control.options : null) : []
    readonly property bool actionHasSingleOption: isAction && actionOptions.length === 1
    readonly property bool actionHasMultiOptions: isAction && actionOptions.length > 1
    readonly property bool acceptsLocalFile: isAction && Boolean(control && control.acceptsLocalFile === true)
    readonly property var selectedActionOptionObj: {
        if (!isAction || actionOptions.length === 0) {
            return null;
        }
        for (let i = 0; i < actionOptions.length; ++i) {
            if (String(actionOptions[i].value) === selectedActionOption) {
                return actionOptions[i];
            }
        }
        return actionOptions[0];
    }

    readonly property bool showSingleOptionHint: actionHasSingleOption
        && Boolean(selectedActionOptionObj)
        && (Boolean(selectedActionOptionObj.hint)
            || String(selectedActionOptionObj.label || "") !== resolvedLabel)

    spacing: Kirigami.Units.smallSpacing
    visible: isAction && (showSingleOptionHint || actionHasMultiOptions || acceptsLocalFile)

    function triggerAction() {
        if (suppressEmit || !isAction || !isWritable) {
            return;
        }
        const args = {};
        const opt = selectedActionOptionObj;
        if (opt && opt.value !== undefined && opt.value !== null && String(opt.value).length > 0) {
            args.option = String(opt.value);
        }
        if (acceptsLocalFile && selectedLocalFile.length > 0) {
            args.localFile = selectedLocalFile;
        }
        const confirmPrompt = (opt && opt.confirm) ? opt.confirm : (control.confirm || null);
        actionTriggered(String(control.id), args, confirmPrompt, Boolean(control.expectsReconnect));
    }

    function openFileDialog() {
        const dlg = fileDialogLoader.item as FileDialog;
        if (dlg) {
            dlg.open();
        }
    }

    function urlToLocalPath(fileUrl) {
        let s = String(fileUrl || "");
        if (s.startsWith("file://")) {
            s = decodeURIComponent(s.slice(7));
        }
        return s;
    }

    function fileBasename(path) {
        const s = String(path || "");
        const idx = s.lastIndexOf("/");
        return idx >= 0 ? s.slice(idx + 1) : s;
    }

    onControlChanged: {
        const nextId = control && control.id ? String(control.id) : "";
        if (nextId !== lastControlId) {
            selectedLocalFile = "";
            lastControlId = nextId;
        }
        const aOpts = (control && control.kind === "action") ? ListUtil.toList(control.options) : [];
        if (aOpts.length > 0) {
            const exists = aOpts.some(function (o) {
                return String(o.value) === selectedActionOption;
            });
            if (!exists || aOpts.length === 1) {
                selectedActionOption = String(aOpts[0].value);
            }
        } else {
            selectedActionOption = "";
        }
    }

    Loader {
        id: fileDialogLoader
        active: actionControl.acceptsLocalFile
        sourceComponent: Component {
            FileDialog {
                id: dlg
                title: actionControl.tr("Select local file", "Выберите локальный файл")
                onAccepted: {
                    actionControl.selectedLocalFile = actionControl.urlToLocalPath(dlg.selectedFile);
                }
            }
        }
    }

    // Single-option hint for action (when combo is hidden)
    PlasmaComponents3.Label {
        id: actionSingleOptionHint
        objectName: "actionSingleOptionHint"
        Layout.fillWidth: true
        visible: actionControl.showSingleOptionHint
        text: {
            const opt = actionControl.selectedActionOptionObj;
            if (!opt) {
                return "";
            }
            const parts = [];
            if (opt.label && String(opt.label) !== actionControl.resolvedLabel) {
                parts.push(String(opt.label));
            }
            if (opt.hint && String(opt.hint) !== actionControl.descriptionText) {
                parts.push(String(opt.hint));
            }
            return parts.join(" · ");
        }
        wrapMode: Text.WordWrap
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        opacity: 0.74
    }

    // Multi-option picker + optional local file chooser for action
    ColumnLayout {
        id: actionExtendedBox
        Layout.fillWidth: true
        visible: actionControl.isAction && (actionControl.actionHasMultiOptions || actionControl.acceptsLocalFile)
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            visible: actionControl.actionHasMultiOptions
            spacing: Kirigami.Units.smallSpacing

            Loader {
                id: actionOptionComboLoader
                active: actionControl.actionHasMultiOptions
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                sourceComponent: Component {
                    PlasmaComponents3.ComboBox {
                        id: actionOptionCombo
                        objectName: "actionOptionCombo"
                        implicitWidth: Kirigami.Units.gridUnit * 10
                        implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.6, 30)
                        enabled: actionControl.isWritable
                        model: actionControl.actionOptions.map(function (o) {
                            return String(o.label || o.value || "");
                        })
                        currentIndex: {
                            const opts = actionControl.actionOptions;
                            for (let i = 0; i < opts.length; ++i) {
                                if (String(opts[i].value) === actionControl.selectedActionOption) {
                                    return i;
                                }
                            }
                            return 0;
                        }
                        onActivated: function (idx) {
                            if (idx >= 0 && idx < actionControl.actionOptions.length) {
                                actionControl.selectedActionOption = String(actionControl.actionOptions[idx].value);
                            }
                        }
                    }
                }
            }

            PlasmaComponents3.Button {
                objectName: "actionMultiButton"
                visible: !actionControl.acceptsLocalFile
                enabled: actionControl.isWritable
                text: (actionControl.control && actionControl.control.buttonLabel)
                    ? String(actionControl.control.buttonLabel)
                    : ""
                icon.name: (actionControl.control && actionControl.control.icon)
                    ? String(actionControl.control.icon)
                    : ""
                highlighted: Boolean(actionControl.control && actionControl.control.emphasis === "primary")
                icon.color: (actionControl.control && actionControl.control.emphasis === "destructive")
                    ? Kirigami.Theme.negativeTextColor
                    : Kirigami.Theme.textColor
                onClicked: actionControl.triggerAction()
            }
        }

        PlasmaComponents3.Label {
            id: actionOptionHintLabel
            objectName: "actionOptionHintLabel"
            Layout.fillWidth: true
            visible: actionControl.actionHasMultiOptions
                && Boolean(actionControl.selectedActionOptionObj && actionControl.selectedActionOptionObj.hint)
                && String(actionControl.selectedActionOptionObj.hint) !== actionControl.descriptionText
            text: (actionControl.selectedActionOptionObj && actionControl.selectedActionOptionObj.hint)
                ? String(actionControl.selectedActionOptionObj.hint)
                : ""
            wrapMode: Text.WordWrap
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.72
        }

        RowLayout {
            id: actionLocalFileRow
            objectName: "actionLocalFileRow"
            Layout.fillWidth: true
            visible: actionControl.acceptsLocalFile
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Button {
                id: actionFileButton
                objectName: "actionFileButton"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                enabled: actionControl.isWritable
                flat: true
                icon.name: "document-open"
                text: actionControl.selectedLocalFile.length > 0
                    ? actionControl.fileBasename(actionControl.selectedLocalFile)
                    : actionControl.tr("Choose local file…", "Выбрать файл…")
                PlasmaComponents3.ToolTip.text: actionControl.selectedLocalFile.length > 0
                    ? actionControl.fileBasename(actionControl.selectedLocalFile)
                    : ""
                PlasmaComponents3.ToolTip.visible: hovered && actionControl.selectedLocalFile.length > 0

                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: "document-open"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Layout.preferredWidth
                        Layout.alignment: Qt.AlignVCenter
                    }

                    PlasmaComponents3.Label {
                        id: actionFileButtonLabel
                        objectName: "actionFileButtonLabel"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        text: actionFileButton.text
                        elide: Text.ElideMiddle
                        maximumLineCount: 1
                        opacity: actionFileButton.enabled ? 1.0 : 0.6
                    }
                }

                onClicked: actionControl.openFileDialog()
            }

            PlasmaComponents3.ToolButton {
                objectName: "actionFileClearButton"
                visible: actionControl.selectedLocalFile.length > 0
                enabled: actionControl.isWritable
                flat: true
                icon.name: "edit-clear"
                display: PlasmaComponents3.AbstractButton.IconOnly
                text: actionControl.tr("Clear selected file", "Очистить выбранный файл")
                onClicked: actionControl.selectedLocalFile = ""
            }

            PlasmaComponents3.Button {
                objectName: "actionFileSubmitButton"
                enabled: actionControl.isWritable
                text: (actionControl.control && actionControl.control.buttonLabel)
                    ? String(actionControl.control.buttonLabel)
                    : ""
                icon.name: (actionControl.control && actionControl.control.icon)
                    ? String(actionControl.control.icon)
                    : ""
                highlighted: Boolean(actionControl.control && actionControl.control.emphasis === "primary")
                icon.color: (actionControl.control && actionControl.control.emphasis === "destructive")
                    ? Kirigami.Theme.negativeTextColor
                    : Kirigami.Theme.textColor
                onClicked: actionControl.triggerAction()
            }
        }
    }
}
