.pragma library

function pad2(n) {
    var v = Math.max(0, Math.floor(n));
    return v < 10 ? "0" + v : String(v);
}

function formatDuration(totalSeconds, forceHours) {
    var sec = Math.max(0, Math.floor(totalSeconds));
    var h = Math.floor(sec / 3600);
    var m = Math.floor((sec % 3600) / 60);
    var s = sec % 60;
    if (h > 0 || forceHours) {
        return pad2(h) + ":" + pad2(m) + ":" + pad2(s);
    }
    return pad2(m) + ":" + pad2(s);
}

function formatMinutesAsClock(minutes) {
    var totalSec = Math.max(0, Math.round(minutes * 60));
    var m = Math.floor(totalSec / 60);
    var s = totalSec % 60;
    return pad2(m) + ":" + pad2(s);
}

function formatPomodoroPreset(focusMin, breakMin) {
    return formatMinutesAsClock(focusMin) + " | " + formatMinutesAsClock(breakMin);
}

function formatTotalTime(totalSeconds) {
    var sec = Math.max(0, Math.floor(totalSeconds || 0));
    if (sec === 0) return "0m";
    if (sec < 60) return sec + "s";
    var h = Math.floor(sec / 3600);
    var m = Math.round((sec % 3600) / 60);
    if (m === 60) {
        h += 1;
        m = 0;
    }
    if (h > 0) {
        return m > 0 ? (h + "h " + m + "m") : (h + "h");
    }
    return m + "m";
}

function parseTimerPresets(jsonStr) {
    try {
        var arr = JSON.parse(jsonStr || "[]");
        if (Array.isArray(arr) && arr.length > 0) {
            var clean = [];
            for (var i = 0; i < arr.length; i++) {
                var v = parseInt(arr[i], 10);
                if (!isNaN(v) && v >= 30) {
                    clean.push(v);
                }
            }
            if (clean.length > 0) return clean;
        }
    } catch (e) {}
    return [900, 1500, 2700, 3600];
}

function parsePomodoroPresets(jsonStr) {
    try {
        var arr = JSON.parse(jsonStr || "[]");
        if (Array.isArray(arr) && arr.length > 0) {
            var clean = [];
            for (var i = 0; i < arr.length; i++) {
                var item = arr[i];
                if (item && item.focus > 0 && item.brk > 0) {
                    clean.push({ focus: parseInt(item.focus, 10), brk: parseInt(item.brk, 10) });
                }
            }
            if (clean.length > 0) return clean;
        }
    } catch (e) {}
    return [
        { focus: 25, brk: 5 },
        { focus: 30, brk: 5 },
        { focus: 50, brk: 10 },
        { focus: 90, brk: 20 }
    ];
}

function computeBreakSeconds(elapsedSeconds, breakMode, flowRatio, fixedBreakMinutes) {
    if (breakMode === "none") {
        return 0;
    }
    if (breakMode === "fixed") {
        return Math.max(60, Math.round(fixedBreakMinutes * 60));
    }
    // Proportional (Flowmodoro style)
    var divisor = Math.max(1, flowRatio || 5);
    var rawSec = Math.round(elapsedSeconds / divisor);
    // At least 60s if elapsed >= 60s, else proportional seconds (>= 15s)
    if (elapsedSeconds >= 60) {
        return Math.max(60, Math.round(rawSec / 30) * 30);
    }
    return Math.max(15, rawSec);
}

function computeStopwatchProgress(elapsedSec, targetMode, recordSec, goalMinutes) {
    var fallbackSec = Math.max(60, (goalMinutes || 30) * 60);
    var targetSec = fallbackSec;
    var trackingRecord = (targetMode === "record" && recordSec > 0);
    if (trackingRecord) {
        targetSec = recordSec;
    }
    var ratio = targetSec > 0 ? (elapsedSec / targetSec) : 0;
    var exceeded = elapsedSec > targetSec && elapsedSec >= 10;
    return {
        targetSec: targetSec,
        trackingRecord: trackingRecord,
        progress: Math.min(1.0, Math.max(0.0, ratio)),
        rawRatio: ratio,
        isNewRecord: trackingRecord && exceeded,
        isGoalReached: !trackingRecord && elapsedSec >= targetSec,
        deltaSec: Math.abs(targetSec - elapsedSec)
    };
}
