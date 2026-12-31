import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

// Native Plasma 6 slider inheriting active Plasma Style and KDE Color Scheme.
PC.Slider {
    id: slider

    // Subtle 100% reference tick when PulseAudio overdrive (>100%) is enabled.
    Rectangle {
        visible: slider.to > 100 && slider.from === 0
        z: 1
        width: 2
        height: Math.max(8, Math.round(slider.availableHeight * 0.45))
        radius: 1
        x: Math.round(slider.leftPadding + slider.availableWidth * 100 / Math.max(1, slider.to) - width / 2)
        y: Math.round(slider.topPadding + (slider.availableHeight - height) / 2)
        color: slider.value > 100 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.disabledTextColor
        opacity: 0.7
    }
}
