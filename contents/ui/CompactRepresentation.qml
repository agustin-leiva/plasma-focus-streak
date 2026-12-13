import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// Panel representation modeled directly after org.kde.plasma.timer:
// - Left: interactive stopwatch/clock icon with live play/pause/stop state glyph inside.
//   Clicking the icon starts/pauses (or stops in continuous stopwatch), configurable.
// - Right: tabular digits ("00:00") + sleek progress bar underneath (in stopwatch, tracks % to record/goal).
//   Clicking the digits opens/closes the big-number popup.
Item {
    id: compactRoot

    required property var appletRoot

    readonly property bool verticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool pinnedWindowOpen: appletRoot.pinned && appletRoot.expanded
    readonly property bool hideDigitsNow: verticalPanel || (pinnedWindowOpen && Plasmoid.configuration.hidePanelTimeWhenPinned)
    readonly property bool showBarNow: Plasmoid.configuration.showPanelProgressBar
        && !(pinnedWindowOpen && Plasmoid.configuration.hidePanelBarWhenPinned)
    readonly property color iconColor: appletRoot.isNewRecord
        ? Kirigami.Theme.positiveTextColor
        : (appletRoot.inBreakPhase ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor)
    readonly property color barColor: appletRoot.isNewRecord
        ? Kirigami.Theme.positiveTextColor
        : (appletRoot.inBreakPhase ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.highlightColor)

    Layout.minimumWidth: verticalPanel ? Kirigami.Units.iconSizes.small : contentRow.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.preferredWidth: Layout.minimumWidth
    Layout.minimumHeight: Kirigami.Units.iconSizes.small

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: Math.round(Kirigami.Units.smallSpacing * 1.25)

        // Interactive Clock / Play-Pause-Stop Logo (like org.kde.plasma.timer)
        Item {
            id: clockLogoItem
            readonly property int iconDim: Math.max(18, Math.min(compactRoot.height - 4, 22))
            Layout.preferredWidth: iconDim
            Layout.preferredHeight: iconDim
            Layout.alignment: Qt.AlignVCenter

            Canvas {
                id: logoCanvas
                anchors.fill: parent
                antialiasing: true

                property color strokeCol: compactRoot.iconColor
                property bool isRunning: compactRoot.appletRoot.running
                property bool canPause: compactRoot.appletRoot.canPauseCurrent
                property bool hovered: iconMouse.containsMouse

                onStrokeColChanged: requestPaint()
                onIsRunningChanged: requestPaint()
                onCanPauseChanged: requestPaint()
                onHoveredChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.reset();
                    var w = width;
                    var h = height;
                    var cx = w / 2;
                    var cy = h / 2 + 0.8;
                    var r = Math.min(w, h) * 0.40;

                    ctx.strokeStyle = strokeCol;
                    ctx.fillStyle = strokeCol;
                    ctx.lineWidth = Math.max(1.6, Math.min(w, h) * 0.085);
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";

                    // Top crown / ears like KDE chronometer / org.kde.plasma.timer icon
                    ctx.beginPath();
                    ctx.moveTo(cx - r * 0.32, cy - r - ctx.lineWidth * 0.9);
                    ctx.lineTo(cx + r * 0.32, cy - r - ctx.lineWidth * 0.9);
                    ctx.stroke();

                    // Angled side button ear
                    var earAng = -Math.PI / 4;
                    ctx.beginPath();
                    ctx.moveTo(cx + Math.cos(earAng) * (r + 0.5), cy + Math.sin(earAng) * (r + 0.5));
                    ctx.lineTo(cx + Math.cos(earAng) * (r + 2.5), cy + Math.sin(earAng) * (r + 2.5));
                    ctx.stroke();

                    // Outer stopwatch circle
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
                    ctx.stroke();

                    // Hover subtle highlight fill
                    if (hovered) {
                        ctx.save();
                        ctx.globalAlpha = 0.14;
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
                        ctx.fill();
                        ctx.restore();
                    }

                    // Inner action glyph: Play triangle when idle/paused, Pause bars when running & pausable, Stop square when running & non-pausable
                    if (!isRunning) {
                        var triR = r * 0.44;
                        ctx.beginPath();
                        ctx.moveTo(cx - triR * 0.65, cy - triR * 0.85);
                        ctx.lineTo(cx + triR * 0.95, cy);
                        ctx.lineTo(cx - triR * 0.65, cy + triR * 0.85);
                        ctx.closePath();
                        ctx.fill();
                    } else if (canPause) {
                        var bw = Math.max(1.6, r * 0.24);
                        var bh = r * 0.78;
                        var gap = r * 0.22;
                        ctx.fillRect(cx - gap - bw, cy - bh / 2, bw, bh);
                        ctx.fillRect(cx + gap, cy - bh / 2, bw, bh);
                    } else {
                        var sq = r * 0.68;
                        ctx.fillRect(cx - sq / 2, cy - sq / 2, sq, sq);
                    }
                }
            }

            MouseArea {
                id: iconMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton
                onClicked: compactRoot.appletRoot.handlePanelIconClick()
            }
        }

        // Time digits + org.kde.plasma.timer style progress bar (auto-hides digits and/or bar while pinned open if configured)
        Item {
            id: digitsContainer
            visible: !compactRoot.hideDigitsNow || (compactRoot.showBarNow && !compactRoot.verticalPanel)
            Layout.preferredWidth: compactRoot.hideDigitsNow ? 40 : Math.max(timeLabel.implicitWidth, 38)
            Layout.preferredHeight: Math.max(
                (compactRoot.hideDigitsNow ? 0 : timeLabel.implicitHeight) + (progressTrack.visible ? 6 : 0),
                compactRoot.height - 2
            )
            Layout.alignment: Qt.AlignVCenter

            PlasmaComponents.Label {
                id: timeLabel
                visible: !compactRoot.hideDigitsNow
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: progressTrack.visible ? -3 : 0
                text: compactRoot.appletRoot.displayTimeText
                font.features: ({ "tnum": 1 })
                font.weight: compactRoot.appletRoot.isNewRecord ? Font.DemiBold : Font.Normal
                color: compactRoot.appletRoot.isNewRecord
                    ? Kirigami.Theme.positiveTextColor
                    : Kirigami.Theme.textColor
                opacity: (compactRoot.appletRoot.paused) ? 0.65 : 1.0
            }

            // Sleek bottom progress bar (centers vertically if time digits are hidden while pinned)
            Rectangle {
                id: progressTrack
                visible: compactRoot.showBarNow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: compactRoot.hideDigitsNow ? undefined : parent.bottom
                anchors.bottomMargin: compactRoot.hideDigitsNow ? 0 : 2
                anchors.verticalCenter: compactRoot.hideDigitsNow ? parent.verticalCenter : undefined
                height: 3
                radius: 1.5
                color: Qt.alpha(Kirigami.Theme.textColor, 0.20)

                Rectangle {
                    id: progressFill
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.round(parent.width * Math.max(0.0, Math.min(1.0, compactRoot.appletRoot.progressFraction)))
                    radius: parent.radius
                    color: compactRoot.barColor

                    Behavior on width {
                        NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
                    }
                }
            }

            MouseArea {
                id: digitsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton
                onClicked: compactRoot.appletRoot.handlePanelTextClick()
                onWheel: function(wheel) {
                    if (!compactRoot.appletRoot.running && !compactRoot.appletRoot.paused && compactRoot.appletRoot.currentMode === "timer") {
                        var delta = wheel.angleDelta.y > 0 ? 60 : -60;
                        compactRoot.appletRoot.adjustIdleTimerSeconds(delta);
                    }
                }
            }
        }
    }
}
