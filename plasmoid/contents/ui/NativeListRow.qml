import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.extras as PlasmaExtras

// Transparent-when-idle native Plasma 6 row using PlasmaExtras.Highlight on hover/active.
PC.ItemDelegate {
    id: rowControl

    hoverEnabled: true
    topPadding: Kirigami.Units.smallSpacing
    bottomPadding: Kirigami.Units.smallSpacing
    leftPadding: Kirigami.Units.mediumSpacing
    rightPadding: Kirigami.Units.mediumSpacing

    background: PlasmaExtras.Highlight {
        visible: rowControl.hovered || rowControl.down || rowControl.highlighted || rowControl.visualFocus
        hovered: rowControl.hovered
        pressed: rowControl.down || rowControl.highlighted
    }
}
