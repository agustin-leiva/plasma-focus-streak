import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// Panel representation modeled after org.kde.plasma.timer with optional circular progress ring on the clock icon
// and customizable bar position (bottom / center-behind / top), dimensions, opacity, colors, and time styling.
Item {
    id: compactRoot

    required property var appletRoot

    readonly property bool verticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool pinnedWindowOpen: appletRoot.pinned && appletRoot.expanded
    readonly property bool wantBar: Plasmoid.configuration.showPanelProgressBar
        && !(pinnedWindowOpen && Plasmoid.configuration.hidePanelBarWhenPinned)
    readonly property bool wantTime: !verticalPanel
        && Plasmoid.configuration.showPanelTime
        && !(pinnedWindowOpen && Plasmoid.configuration.hidePanelTimeWhenPinned)
    // Never allow all 3 elements to disappear simultaneously so the panel item stays clickable
    readonly property bool showIconNow: Plasmoid.configuration.showPanelIcon || (!wantTime && !wantBar)
    readonly property bool hideDigitsNow: !wantTime
    readonly property bool showBarNow: wantBar && !verticalPanel

    readonly property string barPos: Plasmoid.configuration.panelBarPosition || "bottom" // "bottom" | "center" | "top"
    readonly property int barWidthPct: Math.max(30, Math.min(100, Plasmoid.configuration.panelBarWidthPercent || 100))
    readonly property int barThickPx: Math.max(2, Math.min(36, Plasmoid.configuration.panelBarThickness || 3))
    readonly property real barOpacityVal: Math.max(0.10, Math.min(1.0, (Plasmoid.configuration.panelBarOpacity || 100) / 100.0))
    readonly property int timeScalePct: Math.max(70, Math.min(160, Plasmoid.configuration.panelTimeFontScale || 100))
    readonly property bool timeBoldCfg: !!Plasmoid.configuration.panelTimeBold

    readonly property color themeAccent: appletRoot.isNewRecord
        ? Kirigami.Theme.positiveTextColor
        : (appletRoot.inBreakPhase ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.highlightColor)

    readonly property color barColor: (Plasmoid.configuration.panelBarColor && Plasmoid.configuration.panelBarColor.length > 0 && !appletRoot.isNewRecord && !appletRoot.inBreakPhase)
        ? Plasmoid.configuration.panelBarColor
        : themeAccent

    readonly property color timeColor: (Plasmoid.configuration.panelTimeColor && Plasmoid.configuration.panelTimeColor.length > 0 && !appletRoot.isNewRecord)
        ? Plasmoid.configuration.panelTimeColor
        : (appletRoot.isNewRecord ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor)

    readonly property color iconColor: appletRoot.isNewRecord
        ? Kirigami.Theme.positiveTextColor
        : (appletRoot.inBreakPhase ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor)

    Layout.minimumWidth: verticalPanel ? Kirigami.Units.iconSizes.small : contentRow.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.preferredWidth: Layout.minimumWidth
    Layout.minimumHeight: Kirigami.Units.iconSizes.small

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        layoutDirection: (Plasmoid.configuration.panelIconSide === "right") ? Qt.RightToLeft : Qt.LeftToRight
        spacing: Math.round(Kirigami.Units.smallSpacing * 1.25)

        // Interactive Clock / Play-Pause-Stop Logo (with circular progress arc while running when enabled)
        Item {
            id: clockLogoItem
            visible: compactRoot.showIconNow
            readonly property int iconDim: Math.max(12, Math.min(compactRoot.height - 2, Plasmoid.configuration.panelIconSize || 22))
            Layout.preferredWidth: iconDim
            Layout.preferredHeight: iconDim
            Layout.alignment: Qt.AlignVCenter

            Canvas {
                id: logoCanvas
                anchors.fill: parent
                antialiasing: true

                property color strokeCol: compactRoot.iconColor
                property color ringFillCol: compactRoot.barColor
                property bool isRunning: compactRoot.appletRoot.running
                property bool canPause: compactRoot.appletRoot.canPauseCurrent
                property bool ringEnabled: Plasmoid.configuration.panelIconProgressRing
                property real progressVal: compactRoot.appletRoot.progressFraction
                property bool hovered: iconMouse.containsMouse

                onStrokeColChanged: requestPaint()
                onRingFillColChanged: requestPaint()
                onIsRunningChanged: requestPaint()
                onCanPauseChanged: requestPaint()
                onRingEnabledChanged: requestPaint()
                onProgressValChanged: if (ringEnabled && isRunning) requestPaint()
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
                    var lw = Math.max(1.6, Math.min(w, h) * 0.085);

                    ctx.strokeStyle = strokeCol;
                    ctx.fillStyle = strokeCol;
                    ctx.lineWidth = lw;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";

                    // Top crown / ears like KDE chronometer / org.kde.plasma.timer icon
                    ctx.beginPath();
                    ctx.moveTo(cx - r * 0.32, cy - r - lw * 0.9);
                    ctx.lineTo(cx + r * 0.32, cy - r - lw * 0.9);
                    ctx.stroke();

                    var earAng = -Math.PI / 4;
                    ctx.beginPath();
                    ctx.moveTo(cx + Math.cos(earAng) * (r + 0.5), cy + Math.sin(earAng) * (r + 0.5));
                    ctx.lineTo(cx + Math.cos(earAng) * (r + 2.5), cy + Math.sin(earAng) * (r + 2.5));
                    ctx.stroke();

                    // Outer stopwatch circle: animated progress ring ONLY while running & enabled
                    if (ringEnabled && isRunning) {
                        // Dimmed track ring
                        ctx.save();
                        ctx.strokeStyle = Qt.alpha(strokeCol, 0.28);
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
                        ctx.stroke();
                        ctx.restore();

                        // Bright clockwise progress arc
                        var p = Math.max(0.0, Math.min(1.0, progressVal));
                        if (p > 0.005) {
                            ctx.save();
                            ctx.strokeStyle = ringFillCol;
                            ctx.lineWidth = lw * 1.15;
                            ctx.beginPath();
                            ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * p, false);
                            ctx.stroke();
                            ctx.restore();
                        }
                    } else {
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
                        ctx.stroke();
                    }

                    // Hover subtle highlight fill
                    if (hovered) {
                        ctx.save();
                        ctx.globalAlpha = 0.14;
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
                        ctx.fill();
                        ctx.restore();
                    }

                    // Inner action glyph: Play triangle when idle/paused, Pause bars when running & pausable, Stop square when continuous
                    ctx.fillStyle = strokeCol;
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

        // Time digits + customizable progress bar (explicit x/y positioning prevents anchor bugs when toggling pinned)
        Item {
            id: digitsContainer
            visible: !compactRoot.hideDigitsNow || (compactRoot.showBarNow && !compactRoot.verticalPanel)
            readonly property int padH: (compactRoot.barPos === "center" && compactRoot.showBarNow && compactRoot.barThickPx >= 12) ? 8 : 2
            Layout.preferredWidth: compactRoot.hideDigitsNow ? 40 : Math.max(timeLabel.implicitWidth + padH, 38)
            Layout.preferredHeight: Math.max(20, compactRoot.height - 2)
            Layout.alignment: Qt.AlignVCenter

            // Progress bar rendered behind digits (z: 0) with explicit x/y/width/height (no conflicting anchors!)
            Item {
                id: panelBarItem
                visible: compactRoot.showBarNow
                z: 0
                readonly property int effH: Math.max(2, Math.min(compactRoot.barThickPx, Math.max(2, digitsContainer.height - 2)))
                readonly property int effW: Math.max(12, Math.round(digitsContainer.width * (compactRoot.barWidthPct / 100.0)))
                width: effW
                height: effH
                x: Math.round((digitsContainer.width - effW) / 2)
                y: {
                    if (compactRoot.hideDigitsNow || compactRoot.barPos === "center") {
                        return Math.round((digitsContainer.height - effH) / 2);
                    }
                    if (compactRoot.barPos === "top") {
                        return 2;
                    }
                    return Math.max(0, digitsContainer.height - effH - 2);
                }
                opacity: compactRoot.barOpacityVal

                property real animProg: Math.max(0.0, Math.min(1.0, compactRoot.appletRoot.progressFraction))
                Behavior on animProg {
                    NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
                }

                onAnimProgChanged: panelBarCanvas.requestPaint()
                onWidthChanged: panelBarCanvas.requestPaint()
                onHeightChanged: panelBarCanvas.requestPaint()

                Connections {
                    target: compactRoot
                    function onBarColorChanged() { panelBarCanvas.requestPaint(); }
                }

                Canvas {
                    id: panelBarCanvas
                    anchors.fill: parent
                    antialiasing: true
                    readonly property color trackColor: Qt.alpha(Kirigami.Theme.textColor, 0.22)
                    onTrackColorChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        var w = width;
                        var h = height;
                        if (w <= 0 || h <= 0) return;

                        function pillPath(pw) {
                            var r = Math.min(h / 2, pw / 2);
                            ctx.beginPath();
                            ctx.moveTo(r, 0);
                            ctx.lineTo(pw - r, 0);
                            ctx.arc(pw - r, r, r, -Math.PI / 2, Math.PI / 2, false);
                            ctx.lineTo(r, h);
                            ctx.arc(r, r, r, Math.PI / 2, -Math.PI / 2, false);
                            ctx.closePath();
                        }

                        ctx.save();
                        pillPath(w);
                        ctx.fillStyle = trackColor;
                        ctx.fill();
                        ctx.clip();

                        var fillW = w * panelBarItem.animProg;
                        if (fillW > 0.5) {
                            ctx.fillStyle = compactRoot.barColor;
                            if (fillW >= h) {
                                pillPath(fillW);
                                ctx.fill();
                            } else {
                                ctx.fillRect(0, 0, fillW, h);
                            }
                        }
                        ctx.restore();
                    }
                }
            }

            PlasmaComponents.Label {
                id: timeLabel
                z: 2
                visible: !compactRoot.hideDigitsNow
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: {
                    if (!panelBarItem.visible || compactRoot.barPos === "center" || panelBarItem.effH > 6) {
                        return 0;
                    }
                    return compactRoot.barPos === "top" ? 2 : -3;
                }
                text: compactRoot.appletRoot.displayTimeText
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(8, Math.round(Kirigami.Theme.defaultFont.pixelSize * (compactRoot.timeScalePct / 100.0)))
                font.weight: (compactRoot.timeBoldCfg || compactRoot.appletRoot.isNewRecord) ? Font.Bold : Font.Normal
                color: compactRoot.timeColor
                opacity: compactRoot.appletRoot.paused ? 0.65 : 1.0
            }

            MouseArea {
                id: digitsMouse
                z: 3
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
