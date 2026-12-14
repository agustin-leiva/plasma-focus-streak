.pragma library

function dateToKey(dateObj) {
    var y = dateObj.getFullYear();
    var m = dateObj.getMonth() + 1;
    var d = dateObj.getDate();
    return y + "-" + (m < 10 ? "0" + m : m) + "-" + (d < 10 ? "0" + d : d);
}

function shortDayLabel(dateObj) {
    var m = dateObj.getMonth() + 1;
    var d = dateObj.getDate();
    return (d < 10 ? "0" + d : d) + "/" + (m < 10 ? "0" + m : m);
}

function parseHistory(jsonStr) {
    try {
        var arr = JSON.parse(jsonStr || "[]");
        if (Array.isArray(arr)) return arr;
    } catch (e) {}
    return [];
}

function parseRecords(jsonStr) {
    var base = {
        stopwatchMaxSec: 0,
        bestStreakTimer: 0,
        bestStreakPomodoro: 0,
        bestStreakStopwatch: 0,
        bestStreakAll: 0
    };
    try {
        var obj = JSON.parse(jsonStr || "{}");
        if (obj && typeof obj === "object") {
            base.stopwatchMaxSec = obj.stopwatchMaxSec || 0;
            base.bestStreakTimer = obj.bestStreakTimer || 0;
            base.bestStreakPomodoro = obj.bestStreakPomodoro || 0;
            base.bestStreakStopwatch = obj.bestStreakStopwatch || 0;
            base.bestStreakAll = obj.bestStreakAll || 0;
        }
    } catch (e) {}
    return base;
}

function appendSession(historyJson, recordsJson, mode, durationSec, rulesConfig) {
    var sec = Math.floor(durationSec || 0);
    if (sec < 10) {
        return {
            historyJson: historyJson,
            recordsJson: recordsJson,
            brokeStopwatchRecord: false
        };
    }
    var history = parseHistory(historyJson);
    var records = parseRecords(recordsJson);
    var now = new Date();
    var entry = {
        ts: now.getTime(),
        day: dateToKey(now),
        mode: mode,
        sec: sec
    };
    history.push(entry);
    if (history.length > 2500) {
        history = history.slice(history.length - 2500);
    }

    var brokeRecord = false;
    if (mode === "stopwatch" && sec > records.stopwatchMaxSec) {
        brokeRecord = records.stopwatchMaxSec > 0;
        records.stopwatchMaxSec = sec;
    }

    // Recompute best streaks across modes
    var modes = ["all", "timer", "pomodoro", "stopwatch"];
    for (var i = 0; i < modes.length; i++) {
        var m = modes[i];
        var stats = computeModeStats(history, records, m, rulesConfig);
        if (m === "all" && stats.bestStreak > records.bestStreakAll) records.bestStreakAll = stats.bestStreak;
        if (m === "timer" && stats.bestStreak > records.bestStreakTimer) records.bestStreakTimer = stats.bestStreak;
        if (m === "pomodoro" && stats.bestStreak > records.bestStreakPomodoro) records.bestStreakPomodoro = stats.bestStreak;
        if (m === "stopwatch" && stats.bestStreak > records.bestStreakStopwatch) records.bestStreakStopwatch = stats.bestStreak;
    }

    return {
        historyJson: JSON.stringify(history),
        recordsJson: JSON.stringify(records),
        brokeStopwatchRecord: brokeRecord
    };
}

function dayQualifies(bucket, mode, cfg) {
    if (!bucket) return false;
    var minTotal = bucket.totalSec / 60.0;
    var maxSingleMin = bucket.maxSec / 60.0;
    var count = bucket.count;

    if (mode === "timer") {
        if (cfg.timerStreakRule === "sessions") {
            return count >= (cfg.timerStreakMinSessions || 1);
        }
        return minTotal >= (cfg.timerStreakMinMinutes || 20);
    }
    if (mode === "pomodoro") {
        if (cfg.pomodoroStreakRule === "minutes") {
            return minTotal >= (cfg.pomodoroStreakMinMinutes || 25);
        }
        return count >= (cfg.pomodoroStreakMinCycles || 2);
    }
    if (mode === "stopwatch") {
        if (cfg.stopwatchStreakRule === "minutes") {
            return minTotal >= (cfg.stopwatchStreakMinMinutes || 25);
        }
        // Extended single deep-focus session
        return maxSingleMin >= (cfg.stopwatchStreakExtendedMin || 40);
    }
    // "all" combined: qualifies if any sub-bucket meets its mode rule or combined minutes >= timerStreakMinMinutes
    if (bucket.byMode) {
        if (dayQualifies(bucket.byMode.timer, "timer", cfg)) return true;
        if (dayQualifies(bucket.byMode.pomodoro, "pomodoro", cfg)) return true;
        if (dayQualifies(bucket.byMode.stopwatch, "stopwatch", cfg)) return true;
    }
    return minTotal >= (cfg.timerStreakMinMinutes || 20);
}

function buildBuckets(history, modeFilter) {
    var map = {};
    for (var i = 0; i < history.length; i++) {
        var item = history[i];
        if (!item || !item.day || !item.sec) continue;
        if (modeFilter !== "all" && item.mode !== modeFilter) continue;

        if (!map[item.day]) {
            map[item.day] = {
                totalSec: 0,
                maxSec: 0,
                count: 0,
                byMode: {
                    timer: { totalSec: 0, maxSec: 0, count: 0 },
                    pomodoro: { totalSec: 0, maxSec: 0, count: 0 },
                    stopwatch: { totalSec: 0, maxSec: 0, count: 0 }
                }
            };
        }
        var b = map[item.day];
        b.totalSec += item.sec;
        if (item.sec > b.maxSec) b.maxSec = item.sec;
        b.count += 1;

        if (b.byMode[item.mode]) {
            var mb = b.byMode[item.mode];
            mb.totalSec += item.sec;
            if (item.sec > mb.maxSec) mb.maxSec = item.sec;
            mb.count += 1;
        }
    }
    return map;
}

function computeModeStats(history, records, modeFilter, cfg) {
    var buckets = buildBuckets(history, modeFilter);
    var now = new Date();
    now.setHours(12, 0, 0, 0);
    var todayKey = dateToKey(now);
    var todayBucket = buckets[todayKey] || { totalSec: 0, maxSec: 0, count: 0 };

    // Calculate current streak backwards from today (if today isn't met yet, check starting from yesterday)
    var currentStreak = 0;
    var cursor = new Date(now.getTime());
    if (!dayQualifies(buckets[todayKey], modeFilter, cfg)) {
        cursor.setDate(cursor.getDate() - 1);
    }
    for (var step = 0; step < 366; step++) {
        var k = dateToKey(cursor);
        if (dayQualifies(buckets[k], modeFilter, cfg)) {
            currentStreak += 1;
            cursor.setDate(cursor.getDate() - 1);
        } else {
            break;
        }
    }

    // Best streak over sorted recorded days
    var keys = Object.keys(buckets).sort();
    var bestRun = 0;
    var run = 0;
    var prevDate = null;
    for (var j = 0; j < keys.length; j++) {
        var dk = keys[j];
        if (!dayQualifies(buckets[dk], modeFilter, cfg)) {
            run = 0;
            prevDate = null;
            continue;
        }
        var parts = dk.split("-");
        var dt = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10), 12, 0, 0);
        if (prevDate !== null) {
            var diffDays = Math.round((dt.getTime() - prevDate.getTime()) / 86400000);
            run = (diffDays === 1) ? (run + 1) : 1;
        } else {
            run = 1;
        }
        if (run > bestRun) bestRun = run;
        prevDate = dt;
    }

    var storedBest = 0;
    if (records) {
        if (modeFilter === "timer") storedBest = records.bestStreakTimer || 0;
        else if (modeFilter === "pomodoro") storedBest = records.bestStreakPomodoro || 0;
        else if (modeFilter === "stopwatch") storedBest = records.bestStreakStopwatch || 0;
        else storedBest = records.bestStreakAll || 0;
    }

    return {
        currentStreak: currentStreak,
        bestStreak: Math.max(bestRun, currentStreak, storedBest),
        todayMinutes: Math.round(todayBucket.totalSec / 60),
        todaySessions: todayBucket.count,
        todayQualified: dayQualifies(buckets[todayKey], modeFilter, cfg),
        stopwatchRecordSec: records ? (records.stopwatchMaxSec || 0) : 0
    };
}

function buildDailySeries(history, modeFilter, windowDays, metric, cfg) {
    var win = Math.max(7, windowDays || 14);
    var buckets = buildBuckets(history, modeFilter);
    var now = new Date();
    now.setHours(12, 0, 0, 0);
    var points = [];
    var nonZeroCount = 0;

    for (var i = win - 1; i >= 0; i--) {
        var d = new Date(now.getTime());
        d.setDate(d.getDate() - i);
        var key = dateToKey(d);
        var b = buckets[key] || { totalSec: 0, maxSec: 0, count: 0 };
        var val = 0;
        if (metric === "sessions") {
            val = b.count;
        } else if (metric === "maxSession") {
            val = Math.round((b.maxSec / 60.0) * 10) / 10;
        } else {
            val = Math.round((b.totalSec / 60.0) * 10) / 10;
        }
        if (val > 0) nonZeroCount++;
        points.push({
            x: (win - 1) - i,
            dayKey: key,
            label: shortDayLabel(d),
            y: val,
            qualified: dayQualifies(buckets[key], modeFilter, cfg)
        });
    }

    return {
        points: points,
        nonZeroCount: nonZeroCount
    };
}

function generateSampleHistory() {
    var now = new Date();
    now.setHours(15, 0, 0, 0);
    var sample = [];
    // Realistic upward study progression across 14 days across Timer, Pomodoro & Stopwatch
    var baseMins = [20, 25, 0, 30, 38, 35, 45, 42, 50, 55, 48, 60, 65, 72];
    var modes = ["timer", "pomodoro", "stopwatch"];
    for (var i = 13; i >= 0; i--) {
        var mins = baseMins[13 - i];
        if (mins <= 0) continue;
        var d = new Date(now.getTime());
        d.setDate(d.getDate() - i);
        var dayKey = dateToKey(d);
        if (mins >= 45) {
            sample.push({ ts: d.getTime(), day: dayKey, mode: "stopwatch", sec: Math.round(mins * 0.65 * 60) });
            sample.push({ ts: d.getTime() + 3600000, day: dayKey, mode: "pomodoro", sec: Math.round(mins * 0.35 * 60) });
        } else {
            var m = modes[(13 - i) % modes.length];
            sample.push({ ts: d.getTime(), day: dayKey, mode: m, sec: mins * 60 });
        }
    }
    return sample;
}

function normalizeDayKey(rawDay) {
    var s = String(rawDay || "").trim();
    var match = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(s);
    if (!match) {
        return dateToKey(new Date());
    }
    var y = parseInt(match[1], 10);
    var m = parseInt(match[2], 10);
    var d = parseInt(match[3], 10);
    var dt = new Date(y, m - 1, d, 12, 0, 0, 0);
    if (isNaN(dt.getTime())) {
        return dateToKey(new Date());
    }
    return dateToKey(dt);
}

function dayKeyToTimestamp(dayKey, fallbackTs) {
    var clean = normalizeDayKey(dayKey);
    var parts = clean.split("-");
    var base = fallbackTs ? new Date(fallbackTs) : new Date();
    var dt = new Date(
        parseInt(parts[0], 10),
        parseInt(parts[1], 10) - 1,
        parseInt(parts[2], 10),
        base.getHours(),
        base.getMinutes(),
        base.getSeconds(),
        0
    );
    return dt.getTime();
}

function shiftDayKey(dayKey, deltaDays) {
    var clean = normalizeDayKey(dayKey);
    var parts = clean.split("-");
    var dt = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10), 12, 0, 0, 0);
    dt.setDate(dt.getDate() + (deltaDays || 0));
    return dateToKey(dt);
}

function recalculateRecordsFromHistory(history, rulesConfig) {
    var maxSw = 0;
    for (var i = 0; i < history.length; i++) {
        var it = history[i];
        if (it && it.mode === "stopwatch" && (it.sec || 0) > maxSw) {
            maxSw = it.sec;
        }
    }
    var zeroRec = {
        stopwatchMaxSec: maxSw,
        bestStreakTimer: 0,
        bestStreakPomodoro: 0,
        bestStreakStopwatch: 0,
        bestStreakAll: 0
    };
    zeroRec.bestStreakAll = computeModeStats(history, null, "all", rulesConfig).bestStreak;
    zeroRec.bestStreakTimer = computeModeStats(history, null, "timer", rulesConfig).bestStreak;
    zeroRec.bestStreakPomodoro = computeModeStats(history, null, "pomodoro", rulesConfig).bestStreak;
    zeroRec.bestStreakStopwatch = computeModeStats(history, null, "stopwatch", rulesConfig).bestStreak;
    return zeroRec;
}

function buildHistoryList(history, modeFilter, sortMode) {
    var list = [];
    var arr = Array.isArray(history) ? history : [];
    for (var i = 0; i < arr.length; i++) {
        var item = arr[i];
        if (!item || !item.day || !item.sec) continue;
        if (modeFilter && modeFilter !== "all" && item.mode !== modeFilter) continue;
        list.push({
            origIndex: i,
            ts: item.ts || 0,
            day: item.day,
            mode: item.mode || "timer",
            sec: item.sec
        });
    }

    var sm = sortMode || "date_desc";
    list.sort(function(a, b) {
        if (sm === "date_asc") {
            if (a.day !== b.day) return a.day < b.day ? -1 : 1;
            return a.ts - b.ts;
        }
        if (sm === "dur_desc") {
            if (b.sec !== a.sec) return b.sec - a.sec;
            return b.ts - a.ts;
        }
        if (sm === "dur_asc") {
            if (a.sec !== b.sec) return a.sec - b.sec;
            return b.ts - a.ts;
        }
        // Default: date_desc (newest first)
        if (a.day !== b.day) return a.day > b.day ? -1 : 1;
        return b.ts - a.ts;
    });

    return list;
}

function addManualSession(historyJson, mode, dayKey, durationSec, rulesConfig) {
    var sec = Math.max(10, Math.floor(durationSec || 0));
    var history = parseHistory(historyJson);
    var cleanDay = normalizeDayKey(dayKey);
    var validMode = (mode === "pomodoro" || mode === "stopwatch") ? mode : "timer";
    history.push({
        ts: dayKeyToTimestamp(cleanDay, null),
        day: cleanDay,
        mode: validMode,
        sec: sec
    });
    if (history.length > 2500) {
        history = history.slice(history.length - 2500);
    }
    var records = recalculateRecordsFromHistory(history, rulesConfig);
    return {
        historyJson: JSON.stringify(history),
        recordsJson: JSON.stringify(records)
    };
}

function updateSessionAt(historyJson, origIndex, newMode, newDayKey, newDurationSec, rulesConfig) {
    var history = parseHistory(historyJson);
    if (origIndex < 0 || origIndex >= history.length) {
        return null;
    }
    var prev = history[origIndex] || {};
    var cleanDay = normalizeDayKey(newDayKey);
    var validMode = (newMode === "pomodoro" || newMode === "stopwatch") ? newMode : "timer";
    var sec = Math.max(10, Math.floor(newDurationSec || 0));
    history[origIndex] = {
        ts: dayKeyToTimestamp(cleanDay, prev.ts || null),
        day: cleanDay,
        mode: validMode,
        sec: sec
    };
    var records = recalculateRecordsFromHistory(history, rulesConfig);
    return {
        historyJson: JSON.stringify(history),
        recordsJson: JSON.stringify(records)
    };
}

function deleteSessionAt(historyJson, origIndex, rulesConfig) {
    var history = parseHistory(historyJson);
    if (origIndex < 0 || origIndex >= history.length) {
        return null;
    }
    history.splice(origIndex, 1);
    var records = recalculateRecordsFromHistory(history, rulesConfig);
    return {
        historyJson: JSON.stringify(history),
        recordsJson: JSON.stringify(records)
    };
}
