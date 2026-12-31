pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

Item {
    id: gauge
    property var percent: null
    property bool charging: false
    property bool unavailable: false
    property bool lowState: false
    property int gaugeWidth: 20
    property int gaugeHeight: 10
    property string chargingObjectName: "charging-icon"

    readonly property bool known: !unavailable && percent !== null && percent !== undefined
    readonly property bool low: known && (lowState || Number(percent) <= 20)
    readonly property color borderInk: low ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
    readonly property color fillInk: !known
        ? Kirigami.Theme.disabledTextColor
        : low
            ? Kirigami.Theme.negativeTextColor
            : Kirigami.Theme.positiveTextColor

    implicitWidth: gaugeWidth + 3
    implicitHeight: Math.max(gaugeHeight, 16)

    Rectangle {
        id: body
        x: 0
        y: Math.round((parent.height - height) / 2)
        width: gauge.gaugeWidth
        height: gauge.gaugeHeight
        radius: Math.max(2, Math.round(gauge.gaugeHeight * 0.25))
        color: "transparent"
        border.width: 1
        border.color: gauge.borderInk
        opacity: gauge.known ? 0.9 : 0.45

        Rectangle {
            x: parent.width
            y: Math.round((parent.height - height) / 2)
            width: 2
            height: Math.max(4, Math.round(parent.height * 0.4))
            radius: 1
            color: gauge.borderInk
        }

        Rectangle {
            x: 2
            y: 2
            height: Math.max(2, parent.height - 4)
            radius: 1
            width: gauge.known && Number(gauge.percent) > 0
                ? Math.max(1, (parent.width - 4) * Math.max(0, Math.min(100, Number(gauge.percent))) / 100)
                : 0
            color: gauge.fillInk
        }
    }

    // Vector lightning bolt overlaid directly on the battery icon
    Shape {
        id: boltShape
        objectName: gauge.chargingObjectName
        visible: gauge.charging
        anchors.centerIn: body
        width: Math.round(gauge.gaugeHeight * 1.15)
        height: Math.round(gauge.gaugeHeight * 1.75)

        ShapePath {
            strokeWidth: 1.4
            strokeColor: Kirigami.Theme.backgroundColor
            fillColor: Kirigami.Theme.textColor
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: "M 10 1 L 1 12 L 6 12 L 4 21 L 13 9 L 8 9 Z"
            }
        }

        transform: Scale {
            xScale: boltShape.width / 14
            yScale: boltShape.height / 22
        }
    }
}
