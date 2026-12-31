import QtQuick
import org.kde.plasma.private.volume as Pulse

QtObject {
    id: sound

    // plasmashell can load another applet's GlobalConfig in the same engine.
    readonly property Pulse.GlobalConfig config: Pulse.GlobalConfig {}
    readonly property Pulse.VolumeFeedback feedback: Pulse.VolumeFeedback {}
    readonly property Pulse.SinkModel outputs: Pulse.SinkModel {}
    readonly property Pulse.SourceModel inputs: Pulse.SourceModel {}
    readonly property Pulse.SinkInputModel playback: Pulse.SinkInputModel {}
    readonly property Pulse.SourceOutputModel recording: Pulse.SourceOutputModel {}
    readonly property var output: Pulse.PreferredDevice.sink
    readonly property var input: Pulse.PreferredDevice.source
    readonly property int normal: 65536 // PA_VOLUME_NORM
    readonly property int maximum: config.raiseMaximumVolume ? 150 : 100
    readonly property int step: Math.max(1, config.volumeStep)
    readonly property string icon: iconFor(output, false)
    property bool feedbackEnabled: true
    property real wheelRemainder: 0

    function iconFor(target, microphone) {
        return Pulse.AudioIcon.forVolume(target?.volume ?? 0, !target || target.muted, microphone ? "microphone-sensitivity" : "audio-volume");
    }

    function percent(target) {
        return target ? Math.round(target.volume * 100 / normal) : 0;
    }

    function setPercent(target, value) {
        if (!target?.volumeWritable) {
            return;
        }
        const level = Math.max(0, Math.min(maximum, value));
        target.volume = Math.round(level * normal / 100);
    }

    function playFeedback(target, microphone) {
        if (!feedbackEnabled || microphone || !feedback.valid) {
            return;
        }
        const sinkIndex = target?.deviceIndex !== undefined ? target.deviceIndex : (target?.index ?? output?.index);
        if (sinkIndex !== undefined && sinkIndex !== null && sinkIndex >= 0) {
            feedback.play(sinkIndex);
        }
    }

    function wheel(delta, microphone) {
        const target = microphone ? input : output;
        if (!target?.volumeWritable) {
            return;
        }
        wheelRemainder += delta;
        const steps = Math.trunc(wheelRemainder / 120);
        if (!steps) {
            return;
        }
        wheelRemainder -= steps * 120;
        setPercent(target, percent(target) + step * steps);
        playFeedback(target, microphone);
    }
}
