.pragma library

var SETTINGS_KEYS = [
    "language",
    "iconClickAction",
    "textClickAction",
    "showPanelIcon",
    "showPanelTime",
    "showPanelProgressBar",
    "panelIconProgressRing",
    "panelIconSize",
    "panelIconSide",
    "panelBarPosition",
    "panelBarWidthPercent",
    "panelBarThickness",
    "panelBarOpacity",
    "panelBarColor",
    "panelTimeFontScale",
    "panelTimeBold",
    "panelTimeColor",
    "hidePanelTimeWhenPinned",
    "hidePanelBarWhenPinned",
    "showClockAnimation",
    "popupSizePreset",
    "minimalSizePreset",
    "minimalWidth",
    "minimalHeight",
    "hubSizePreset",
    "hubWidth",
    "hubHeight",
    "keepTimeOnShrink",
    "keepProgressBarOnShrink",
    "keepButtonsOnShrink",
    "keepToolbarOnShrink",
    "keepBadgeOnShrink",
    "keepRingOnShrink",
    "windowProgressBarWidthPercent",
    "windowProgressBarThickness",
    "windowBarPosition",
    "windowBarOpacity",
    "windowBarColor",
    "windowTimeFontScale",
    "windowTimeBold",
    "windowTimeColor",
    "windowEdgeMargin",
    "windowTimeBarSpacing",
    "playSoundOnFinish",
    "soundPath",
    "sendNotifications",
    "notifyStreakBroken",
    "notifyCategoryRecord",
    "notifyGlobalRecord",
    "registerAppLauncher",
    "syncSharedHistory",
    "syncLiveTimer",
    "hubFontScale",
    "defaultMode",
    "lastTimerSeconds",
    "lastPomodoroFocusMinutes",
    "lastPomodoroBreakMinutes",
    "pomodoroLongBreakMinutes",
    "pomodoroCyclesBeforeLong",
    "stopwatchAllowPause",
    "stopwatchProgressTarget",
    "stopwatchGoalMinutes",
    "breakMode",
    "flowRatio",
    "fixedBreakMinutes",
    "autoStartBreak",
    "stopwatchSavePolicy",
    "stopwatchMinSaveMinutes",
    "countdownSavePolicy",
    "countdownMinSaveMinutes",
    "activeCategoryId",
    "timerCategoryId",
    "pomodoroCategoryId",
    "stopwatchCategoryId",
    "timerStreakRule",
    "timerStreakMinMinutes",
    "timerStreakMinSessions",
    "pomodoroStreakRule",
    "pomodoroStreakMinCycles",
    "pomodoroStreakMinMinutes",
    "stopwatchStreakRule",
    "stopwatchStreakMinMinutes",
    "stopwatchStreakExtendedMin",
    "chartWindowDays",
    "chartProjectionDays",
    "chartFitMode",
    "chartMetric",
    "chartGranularity",
    "lastStreaksCategory",
    "lastHistoryCategory",
    "hubShowTimer",
    "hubShowPomodoro",
    "hubShowStopwatch",
    "hubShowStreaks",
    "hubShowHistory",
    "streaksShowAll",
    "streaksShowTimer",
    "streaksShowPomodoro",
    "streaksShowStopwatch",
    "historyShowAll",
    "historyShowTimer",
    "historyShowPomodoro",
    "historyShowStopwatch",
    "ctxShowSessionControls",
    "ctxShowStopwatch",
    "ctxShowTimer",
    "ctxShowPomodoro",
    "ctxShowCategories",
    "ctxShowToggleHub",
    "ctxShowToggleRing",
    "ctxShowCycleSize",
    "ctxShowPin",
    "ctxShowSettings",
    "lastHubTabId",
    "lastStreaksFilter",
    "lastHistoryFilter",
    "lastHistorySort"
];

var B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

// Pure JS UTF-8 -> Base64 encoder (avoids deprecated Qt.btoa(string) warnings)
function utf8ToBase64(str) {
    var utf8 = unescape(encodeURIComponent(str));
    var out = "";
    var len = utf8.length;
    for (var i = 0; i < len; i += 3) {
        var b0 = utf8.charCodeAt(i);
        var hasB1 = (i + 1) < len;
        var hasB2 = (i + 2) < len;
        var b1 = hasB1 ? utf8.charCodeAt(i + 1) : 0;
        var b2 = hasB2 ? utf8.charCodeAt(i + 2) : 0;

        var triplet = (b0 << 16) | (b1 << 8) | b2;
        out += B64_CHARS.charAt((triplet >> 18) & 63);
        out += B64_CHARS.charAt((triplet >> 12) & 63);
        out += hasB1 ? B64_CHARS.charAt((triplet >> 6) & 63) : "=";
        out += hasB2 ? B64_CHARS.charAt(triplet & 63) : "=";
    }
    return out;
}

function urlToLocalPath(fileUrl) {
    var s = String(fileUrl || "");
    if (s.indexOf("file://") === 0) {
        s = decodeURIComponent(s.substring(7));
    }
    return s;
}

function shellQuote(pathStr) {
    return "'" + String(pathStr).replace(/'/g, "'\\''") + "'";
}

function buildWriteCommand(localPath, jsonContent) {
    var b64 = utf8ToBase64(jsonContent);
    return "printf '%s' '" + b64 + "' | base64 -d > " + shellQuote(localPath);
}

function buildReadCommand(localPath) {
    return "cat -- " + shellQuote(localPath);
}

function buildBackupPayload(configSource, includeSettings, includePresets, includeProgress) {
    var sections = {};

    if (includeSettings) {
        var sObj = {};
        for (var i = 0; i < SETTINGS_KEYS.length; i++) {
            var k = SETTINGS_KEYS[i];
            if (configSource[k] !== undefined) {
                sObj[k] = configSource[k];
            }
        }
        sections.settings = sObj;
    }

    if (includePresets) {
        var tPresets = [];
        var pPresets = [];
        try { tPresets = JSON.parse(configSource.timerPresetsJson || "[]"); } catch (e) {}
        try { pPresets = JSON.parse(configSource.pomodoroPresetsJson || "[]"); } catch (e2) {}
        var cats = [];
        try { cats = JSON.parse(configSource.categoriesJson || "[]"); } catch (e2b) {}
        sections.presets = {
            timerPresets: tPresets,
            pomodoroPresets: pPresets,
            categories: cats
        };
    }

    if (includeProgress) {
        var hist = [];
        var rec = {};
        try { hist = JSON.parse(configSource.sessionsHistoryJson || "[]"); } catch (e3) {}
        try { rec = JSON.parse(configSource.recordsJson || "{}"); } catch (e4) {}
        sections.progress = {
            sessionsHistory: hist,
            records: rec
        };
    }

    var payload = {
        app: "io.github.agustin-arg.focustimerstreaks",
        formatVersion: 1,
        exportedAt: new Date().toISOString(),
        sections: sections
    };

    return JSON.stringify(payload, null, 2);
}

function inspectBackup(rawJsonText) {
    try {
        var data = JSON.parse(rawJsonText);
        if (!data || typeof data !== "object" || !data.sections || typeof data.sections !== "object") {
            return { valid: false };
        }
        var sec = data.sections;
        var hasSettings = !!(sec.settings && typeof sec.settings === "object" && Object.keys(sec.settings).length > 0);
        var settingsCount = hasSettings ? Object.keys(sec.settings).length : 0;

        var hasPresets = !!(sec.presets && typeof sec.presets === "object"
            && (Array.isArray(sec.presets.timerPresets)
                || Array.isArray(sec.presets.pomodoroPresets)
                || Array.isArray(sec.presets.categories)));
        var timerCount = (hasPresets && Array.isArray(sec.presets.timerPresets)) ? sec.presets.timerPresets.length : 0;
        var pomoCount = (hasPresets && Array.isArray(sec.presets.pomodoroPresets)) ? sec.presets.pomodoroPresets.length : 0;
        var catCount = (hasPresets && Array.isArray(sec.presets.categories)) ? sec.presets.categories.length : 0;

        var hasProgress = !!(sec.progress && typeof sec.progress === "object"
            && (Array.isArray(sec.progress.sessionsHistory) || (sec.progress.records && typeof sec.progress.records === "object")));
        var sessCount = (hasProgress && Array.isArray(sec.progress.sessionsHistory)) ? sec.progress.sessionsHistory.length : 0;
        var maxRecordSec = (hasProgress && sec.progress.records && sec.progress.records.stopwatchMaxSec)
            ? parseInt(sec.progress.records.stopwatchMaxSec, 10) || 0
            : 0;

        if (!hasSettings && !hasPresets && !hasProgress) {
            return { valid: false };
        }

        return {
            valid: true,
            exportedAt: data.exportedAt || "",
            hasSettings: hasSettings,
            settingsCount: settingsCount,
            hasPresets: hasPresets,
            timerCount: timerCount,
            pomoCount: pomoCount,
            catCount: catCount,
            hasProgress: hasProgress,
            sessionsCount: sessCount,
            maxRecordSec: maxRecordSec,
            sections: sec
        };
    } catch (e) {
        return { valid: false };
    }
}

function mergeProgressData(currentHistoryJson, currentRecordsJson, importedProgress) {
    var curHist = [];
    var curRec = {
        stopwatchMaxSec: 0,
        bestStreakTimer: 0,
        bestStreakPomodoro: 0,
        bestStreakStopwatch: 0,
        bestStreakAll: 0
    };
    try { curHist = JSON.parse(currentHistoryJson || "[]"); } catch (e) {}
    try {
        var r = JSON.parse(currentRecordsJson || "{}");
        if (r && typeof r === "object") {
            curRec.stopwatchMaxSec = r.stopwatchMaxSec || 0;
            curRec.bestStreakTimer = r.bestStreakTimer || 0;
            curRec.bestStreakPomodoro = r.bestStreakPomodoro || 0;
            curRec.bestStreakStopwatch = r.bestStreakStopwatch || 0;
            curRec.bestStreakAll = r.bestStreakAll || 0;
        }
    } catch (e2) {}

    var seen = {};
    var combined = [];
    for (var i = 0; i < curHist.length; i++) {
        var a = curHist[i];
        if (!a || !a.ts) continue;
        var ka = a.ts + "_" + a.mode + "_" + a.sec;
        if (!seen[ka]) {
            seen[ka] = true;
            combined.push(a);
        }
    }

    var impHist = Array.isArray(importedProgress.sessionsHistory) ? importedProgress.sessionsHistory : [];
    for (var j = 0; j < impHist.length; j++) {
        var b = impHist[j];
        if (!b || !b.ts || !b.day || !b.sec) continue;
        var kb = b.ts + "_" + b.mode + "_" + b.sec;
        if (!seen[kb]) {
            seen[kb] = true;
            combined.push(b);
        }
    }

    combined.sort(function(x, y) { return (x.ts || 0) - (y.ts || 0); });
    if (combined.length > 2500) {
        combined = combined.slice(combined.length - 2500);
    }

    var impRec = importedProgress.records || {};
    var mergedRec = {
        stopwatchMaxSec: Math.max(curRec.stopwatchMaxSec, impRec.stopwatchMaxSec || 0),
        bestStreakTimer: Math.max(curRec.bestStreakTimer, impRec.bestStreakTimer || 0),
        bestStreakPomodoro: Math.max(curRec.bestStreakPomodoro, impRec.bestStreakPomodoro || 0),
        bestStreakStopwatch: Math.max(curRec.bestStreakStopwatch, impRec.bestStreakStopwatch || 0),
        bestStreakAll: Math.max(curRec.bestStreakAll, impRec.bestStreakAll || 0)
    };

    return {
        sessionsHistoryJson: JSON.stringify(combined),
        recordsJson: JSON.stringify(mergedRec)
    };
}
