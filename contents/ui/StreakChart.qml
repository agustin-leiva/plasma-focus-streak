import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/Regression.js" as Reg

// Native QML Canvas scatter + regression/curve fit + dashed future forecast chart.
Item {
    id: chartRoot

    required property var appletRoot
    property var historyPoints: []      // [{ x, dayKey, label, y, qualified }]
    property int nonZeroCount: 0
    property int projectionDays: 5
    property string fitMode: "auto"     // "auto" | "linear" | "curve"
    property string unitSuffix: "m"
    property bool isPerSession: false

    readonly property var forecastData: Reg.computeForecast(historyPoints, projectionDays, fitMode, new Date(), isPerSession)
    property int hoveredIndex: -1       // 0 .. historyPoints.length + forecastPoints.length - 1

    onHistoryPointsChanged: { hoveredIndex = -1; plotCanvas.requestPaint(); }
    onProjectionDaysChanged: plotCanvas.requestPaint()
    onFitModeChanged: plotCanvas.requestPaint()
    onIsPerSessionChanged: plotCanvas.requestPaint()
    onHoveredIndexChanged: plotCanvas.requestPaint()
    onWidthChanged: plotCanvas.requestPaint()
    onHeightChanged: plotCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    }

    Canvas {
        id: plotCanvas
        anchors.fill: parent
        anchors.margins: 6
        antialiasing: true

        readonly property color colText: Kirigami.Theme.textColor
        readonly property color colMuted: Qt.alpha(Kirigami.Theme.textColor, 0.55)
        readonly property color colGrid: Qt.alpha(Kirigami.Theme.textColor, 0.11)
        readonly property color colPoint: Qt.alpha(Kirigami.Theme.highlightColor, 0.85)
        readonly property color colQual: Kirigami.Theme.positiveTextColor
        readonly property color colFit: Kirigami.Theme.highlightColor
        readonly property color colForecast: Kirigami.Theme.neutralTextColor

        onColTextChanged: requestPaint()
        onColFitChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();

            var w = width;
            var h = height;
            if (w < 60 || h < 50) return;

            var hist = chartRoot.historyPoints || [];
            var fitted = chartRoot.forecastData.fittedPoints || [];
            var future = chartRoot.forecastData.forecastPoints || [];
            var totalCount = hist.length + future.length;
            if (hist.length === 0 || totalCount < 2) return;

            var padL = 32;
            var padR = 12;
            var padT = 14;
            var padB = 22;
            var plotW = Math.max(10, w - padL - padR);
            var plotH = Math.max(10, h - padT - padB);

            // Compute Y scale
            var maxY = 10;
            for (var i = 0; i < hist.length; i++) {
                if (hist[i].y > maxY) maxY = hist[i].y;
            }
            for (var j = 0; j < fitted.length; j++) {
                if (fitted[j].y > maxY) maxY = fitted[j].y;
            }
            for (var k = 0; k < future.length; k++) {
                if (future[k].y > maxY) maxY = future[k].y;
            }
            maxY = Math.ceil(maxY * 1.15);
            if (maxY < 5) maxY = 5;

            function mapX(idx) {
                return padL + (idx / Math.max(1, totalCount - 1)) * plotW;
            }
            function mapY(val) {
                var clamped = Math.max(0, Math.min(maxY, val));
                return padT + plotH - (clamped / maxY) * plotH;
            }

            // Shaded forecast future zone
            if (future.length > 0 && hist.length > 0) {
                var splitX = (mapX(hist.length - 1) + mapX(hist.length)) / 2;
                ctx.save();
                ctx.fillStyle = Qt.alpha(colFit, 0.07);
                ctx.fillRect(splitX, padT, (padL + plotW) - splitX, plotH);

                ctx.strokeStyle = Qt.alpha(colText, 0.22);
                ctx.lineWidth = 1;
                if (ctx.setLineDash) ctx.setLineDash([3, 3]);
                ctx.beginPath();
                ctx.moveTo(splitX, padT);
                ctx.lineTo(splitX, padT + plotH);
                ctx.stroke();
                ctx.restore();
            }

            // Horizontal grid lines + Y labels
            ctx.save();
            ctx.font = "10px sans-serif";
            ctx.textAlign = "right";
            ctx.textBaseline = "middle";
            var ticks = 3;
            for (var g = 0; g <= ticks; g++) {
                var valG = Math.round((maxY * g) / ticks);
                var yg = mapY(valG);
                ctx.strokeStyle = colGrid;
                ctx.lineWidth = 1;
                ctx.beginPath();
                ctx.moveTo(padL, yg);
                ctx.lineTo(padL + plotW, yg);
                ctx.stroke();

                ctx.fillStyle = colMuted;
                ctx.fillText(String(valG), padL - 5, yg);
            }
            ctx.restore();

            // X axis date labels (start, mid, today, end of forecast)
            ctx.save();
            ctx.font = "10px sans-serif";
            ctx.fillStyle = colMuted;
            ctx.textBaseline = "top";
            var labelIndices = [0, Math.floor((hist.length - 1) / 2), hist.length - 1];
            if (future.length > 0) {
                labelIndices.push(totalCount - 1);
            }
            for (var li = 0; li < labelIndices.length; li++) {
                var idxL = labelIndices[li];
                var lbl = idxL < hist.length ? hist[idxL].label : future[idxL - hist.length].label;
                var xl = mapX(idxL);
                ctx.textAlign = (li === 0) ? "left" : (li === labelIndices.length - 1 ? "right" : "center");
                ctx.fillText(lbl, xl, padT + plotH + 5);
            }
            ctx.restore();

            // Fitted historical regression/curve line (solid)
            if (fitted.length >= 2) {
                ctx.save();
                ctx.strokeStyle = colFit;
                ctx.lineWidth = 2.0;
                ctx.lineJoin = "round";
                ctx.lineCap = "round";
                ctx.beginPath();
                for (var fi = 0; fi < fitted.length; fi++) {
                    var fx = mapX(fi);
                    var fy = mapY(fitted[fi].y);
                    if (fi === 0) ctx.moveTo(fx, fy);
                    else ctx.lineTo(fx, fy);
                }
                ctx.stroke();
                ctx.restore();
            }

            // Projected future regression/curve line (dashed) + hollow forecast points
            if (future.length > 0 && fitted.length > 0) {
                ctx.save();
                ctx.strokeStyle = colForecast;
                ctx.lineWidth = 2.0;
                if (ctx.setLineDash) ctx.setLineDash([5, 4]);
                ctx.beginPath();
                ctx.moveTo(mapX(fitted.length - 1), mapY(fitted[fitted.length - 1].y));
                for (var pi = 0; pi < future.length; pi++) {
                    var pIdx = hist.length + pi;
                    ctx.lineTo(mapX(pIdx), mapY(future[pi].y));
                }
                ctx.stroke();
                if (ctx.setLineDash) ctx.setLineDash([]);

                // Hollow diamond/circle points for forecast days
                for (var pj = 0; pj < future.length; pj++) {
                    var fIdx = hist.length + pj;
                    var pxF = mapX(fIdx);
                    var pyF = mapY(future[pj].y);
                    var rF = (chartRoot.hoveredIndex === fIdx) ? 4.5 : 3.2;
                    ctx.beginPath();
                    ctx.arc(pxF, pyF, rF, 0, Math.PI * 2, false);
                    ctx.fillStyle = Kirigami.Theme.backgroundColor;
                    ctx.fill();
                    ctx.lineWidth = 1.8;
                    ctx.strokeStyle = colForecast;
                    ctx.stroke();
                }
                ctx.restore();
            }

            // Historical scatter points (daily values; green if streak rule met, blue/muted otherwise)
            ctx.save();
            for (var hi = 0; hi < hist.length; hi++) {
                var hx = mapX(hi);
                var hy = mapY(hist[hi].y);
                var isHov = (chartRoot.hoveredIndex === hi);
                var ptR = isHov ? 5.2 : (hist[hi].qualified ? 4.0 : 3.2);

                if (hist[hi].qualified) {
                    ctx.beginPath();
                    ctx.arc(hx, hy, ptR + 2, 0, Math.PI * 2, false);
                    ctx.fillStyle = Qt.alpha(colQual, 0.20);
                    ctx.fill();
                }

                ctx.beginPath();
                ctx.arc(hx, hy, ptR, 0, Math.PI * 2, false);
                ctx.fillStyle = hist[hi].qualified
                    ? colQual
                    : (hist[hi].y > 0 ? colPoint : Qt.alpha(colText, 0.28));
                ctx.fill();
            }
            ctx.restore();

            // Hover tooltip pill
            if (chartRoot.hoveredIndex >= 0 && chartRoot.hoveredIndex < totalCount) {
                var hIdx = chartRoot.hoveredIndex;
                var isFuture = hIdx >= hist.length;
                var item = isFuture ? future[hIdx - hist.length] : hist[hIdx];
                var tipText = (isFuture ? "⟡ " : "") + item.label + ": " + item.y + " " + chartRoot.unitSuffix;
                ctx.save();
                ctx.font = "bold 10px sans-serif";
                var tw = ctx.measureText(tipText).width + 12;
                var th = 18;
                var tx = Math.max(padL, Math.min(w - padR - tw, mapX(hIdx) - tw / 2));
                var ty = Math.max(2, mapY(item.y) - th - 8);

                ctx.fillStyle = Qt.alpha(Kirigami.Theme.backgroundColor, 0.92);
                ctx.strokeStyle = isFuture ? colForecast : colFit;
                ctx.lineWidth = 1;
                ctx.beginPath();
                ctx.rect(tx, ty, tw, th);
                ctx.fill();
                ctx.stroke();

                ctx.fillStyle = colText;
                ctx.textAlign = "center";
                ctx.textBaseline = "middle";
                ctx.fillText(tipText, tx + tw / 2, ty + th / 2);
                ctx.restore();
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            hoverEnabled: true
            onPositionChanged: function(mouse) {
                var hist = chartRoot.historyPoints || [];
                var future = chartRoot.forecastData.forecastPoints || [];
                var total = hist.length + future.length;
                if (total < 2) {
                    chartRoot.hoveredIndex = -1;
                    return;
                }
                var padL = 32;
                var padR = 12;
                var plotW = Math.max(10, width - padL - padR);
                var rel = (mouse.x - padL) / plotW;
                var idx = Math.round(rel * (total - 1));
                chartRoot.hoveredIndex = Math.max(0, Math.min(total - 1, idx));
            }
            onExited: chartRoot.hoveredIndex = -1
        }
    }

    // Subtle overlay note when history is completely empty
    PlasmaComponents.Label {
        anchors.centerIn: parent
        width: parent.width - Kirigami.Units.largeSpacing * 2
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        visible: chartRoot.nonZeroCount === 0
        text: chartRoot.appletRoot.t("chartEmpty")
        opacity: 0.65
        font: Kirigami.Theme.smallFont
    }
}
