pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "I18n.js" as I18n

Item {
    id: headerRoot

    required property int tab
    required property int popupWidth
    required property bool inSection
    required property bool busy
    required property bool loading
    required property bool hasAnyDevice
    required property string title
    property ShellTranslations translations: null

    signal tabSelected(int index)
    signal backRequested()
    signal refreshRequested()

    Kirigami.Theme.colorSet: Kirigami.Theme.Header
    Kirigami.Theme.inherit: false

    implicitWidth: Math.max(340, Math.min(540, popupWidth))
    implicitHeight: Math.max(topTabRow.implicitHeight, subNavRow.implicitHeight)
        + Kirigami.Units.smallSpacing * 2 + separator.implicitHeight

    function tr(enText, ruText) {
        return translations ? translations.tr(enText, ruText) : I18n.tr(null, enText, ruText);
    }

    function focusBack() {
        back.forceActiveFocus(Qt.TabFocusReason);
    }

    Rectangle {
        anchors.fill: parent
        color: Kirigami.Theme.backgroundColor
    }

    RowLayout {
        id: topTabRow
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            bottom: separator.top
            leftMargin: Kirigami.Units.smallSpacing
            rightMargin: Kirigami.Units.smallSpacing
            topMargin: Kirigami.Units.smallSpacing
            bottomMargin: Kirigami.Units.smallSpacing
        }
        visible: !headerRoot.inSection
        spacing: Kirigami.Units.smallSpacing

        PC.TabBar {
            id: mainTabBar
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: headerRoot.tab

            PC.TabButton {
                objectName: "tab-0"
                text: headerRoot.tr("Sound", "Звук")
                icon.name: "audio-volume-high"
                onClicked: headerRoot.tabSelected(0)
            }

            PC.TabButton {
                objectName: "tab-1"
                text: headerRoot.tr("Mixer", "Микшер")
                icon.name: "audio-card"
                onClicked: headerRoot.tabSelected(1)
            }
        }

        PC.ToolButton {
            objectName: "header-refresh"
            visible: !headerRoot.hasAnyDevice && !headerRoot.loading
            flat: true
            icon.name: "view-refresh"
            display: PC.AbstractButton.IconOnly
            text: headerRoot.tr("Refresh audio devices", "Обновить список устройств")
            PC.ToolTip.text: text
            PC.ToolTip.visible: hovered
            onClicked: headerRoot.refreshRequested()
        }

        BusySpinner {}
    }

    RowLayout {
        id: subNavRow
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            bottom: separator.top
            leftMargin: Kirigami.Units.smallSpacing
            rightMargin: Kirigami.Units.smallSpacing
            topMargin: Kirigami.Units.smallSpacing
            bottomMargin: Kirigami.Units.smallSpacing
        }
        visible: headerRoot.inSection
        spacing: Kirigami.Units.smallSpacing

        PC.ToolButton {
            id: back
            objectName: "back"
            text: headerRoot.tr("Back", "Назад")
            icon.name: "go-previous"
            display: PC.AbstractButton.IconOnly
            onClicked: headerRoot.backRequested()
        }

        Kirigami.Heading {
            Layout.fillWidth: true
            level: 3
            text: headerRoot.title
            elide: Text.ElideRight
        }

        BusySpinner {}
    }

    Kirigami.Separator {
        id: separator
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
    }

    component BusySpinner: PC.BusyIndicator {
        visible: headerRoot.busy || headerRoot.loading
        running: visible
        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
        Layout.preferredHeight: Layout.preferredWidth
    }
}
