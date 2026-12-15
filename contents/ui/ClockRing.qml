import QtQuick
import org.kde.kirigami as Kirigami

// Clock dial progress ring in Minimal window: fills its circular border smoothly as session progresses
// (no orbiting dot).
Item {
    id: ringRoot

    property real progress: 0.0          // 0.0 .. 1.0
    property bool running: false
    property bool isBreak: false
    property bool isNewRecord: false
    property bool indeterminate: false
    property real lineWidth: 8
    property color accentColor: isNewRecord
        ? Kirigami.Theme.positiveTextColor
        : (isBreak ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.highlightColor)
    property color trackColor: Qt.alpha(Kirigami.Theme.textColor, 0.14)

    property real animProgress: Math.max(0.0, Math.min(1.0, progress))
    Behavior on animProgress {
        NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
    }

    onAnimProgressChanged: ringCanvas.requestPaint()
    onAccentColorChanged: ringCanvas.requestPaint()
    onTrackColorChanged: ringCanvas.requestPaint()
    onRunningChanged: ringCanvas.requestPaint()
    onIsNewRecordChanged: ringCanvas.requestPaint()
    onWidthChanged: ringCanvas.requestPaint()
    onHeightChanged: ringCanvas.requestPaint()

    Canvas {
        id: ringCanvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();

            var w = width;
            var h = height;
            var size = Math.min(w, h);
            if (size <= ringRoot.lineWidth * 2) return;

            var cx = w / 2;
            var cy = h / 2;
            var radius = (size / 2) - ringRoot.lineWidth;

            // Subtle clock tick marks around dial (12 ticks)
            ctx.save();
            ctx.strokeStyle = Qt.alpha(Kirigami.Theme.textColor, 0.22);
            ctx.lineWidth = 1.5;
            for (var t = 0; t < 12; t++) {
                var ang = (t * 30) * Math.PI / 180;
                var rInner = radius - ringRoot.lineWidth * 0.9;
                var rOuter = radius - ringRoot.lineWidth * 0.35;
                ctx.beginPath();
                ctx.moveTo(cx + Math.cos(ang) * rInner, cy + Math.sin(ang) * rInner);
                ctx.lineTo(cx + Math.cos(ang) * rOuter, cy + Math.sin(ang) * rOuter);
                ctx.stroke();
            }
            ctx.restore();

            // Background track
            ctx.beginPath();
            ctx.arc(cx, cy, radius, 0, Math.PI * 2, false);
            ctx.lineWidth = ringRoot.lineWidth;
            ctx.strokeStyle = ringRoot.trackColor;
            ctx.stroke();

            // Subtle outer glow when beating a record
            if (ringRoot.running && ringRoot.isNewRecord) {
                ctx.beginPath();
                ctx.arc(cx, cy, radius, 0, Math.PI * 2, false);
                ctx.lineWidth = ringRoot.lineWidth + 3;
                ctx.strokeStyle = Qt.alpha(ringRoot.accentColor, 0.25);
                ctx.stroke();
            }

            // Progress arc filling the clock border
            var p = ringRoot.animProgress;
            if (p > 0.002) {
                var startRad = -Math.PI / 2;
                var endRad = startRad + (Math.PI * 2 * p);
                ctx.beginPath();
                ctx.arc(cx, cy, radius, startRad, endRad, false);
                ctx.lineWidth = ringRoot.lineWidth;
                ctx.lineCap = "round";
                ctx.strokeStyle = ringRoot.accentColor;
                ctx.stroke();
            }
        }
    }
}
