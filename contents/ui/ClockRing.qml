import QtQuick
import org.kde.kirigami as Kirigami

// Animated Fokus-inspired clock ring: smooth progress arc in countdown/target modes,
// plus subtle breathing/sweeping second hand while running, with option to hide.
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

    property real sweepAngle: 0

    NumberAnimation on sweepAngle {
        from: 0
        to: 360
        duration: 4000
        loops: Animation.Infinite
        running: ringRoot.visible && ringRoot.running
    }

    onProgressChanged: ringCanvas.requestPaint()
    onSweepAngleChanged: ringCanvas.requestPaint()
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

            // Subtle clock tick marks around dial (12 ticks like Fokus clock face)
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

            // Progress arc
            var p = Math.max(0.0, Math.min(1.0, ringRoot.progress));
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

            // Orbiting pulse dot while running (gives live clock animation feedback)
            if (ringRoot.running) {
                var dotRad = (-90 + ringRoot.sweepAngle) * Math.PI / 180;
                var dx = cx + Math.cos(dotRad) * radius;
                var dy = cy + Math.sin(dotRad) * radius;

                if (ringRoot.isNewRecord) {
                    ctx.beginPath();
                    ctx.arc(cx, cy, radius, 0, Math.PI * 2, false);
                    ctx.lineWidth = ringRoot.lineWidth + 3;
                    ctx.strokeStyle = Qt.alpha(ringRoot.accentColor, 0.25);
                    ctx.stroke();
                }

                ctx.beginPath();
                ctx.arc(dx, dy, ringRoot.lineWidth * 0.58, 0, Math.PI * 2, false);
                ctx.fillStyle = Kirigami.Theme.backgroundColor;
                ctx.fill();
                ctx.beginPath();
                ctx.arc(dx, dy, ringRoot.lineWidth * 0.44, 0, Math.PI * 2, false);
                ctx.fillStyle = ringRoot.accentColor;
                ctx.fill();
            }
        }
    }
}
