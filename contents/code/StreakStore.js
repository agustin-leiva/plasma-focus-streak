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

// ==================== CATEGORIES & PER-CATEGORY PRESETS ====================

function parseCategories(jsonStr) {
    try {
        var arr = JSON.parse(jsonStr || "[]");
        if (Array.isArray(arr)) {
            var clean = [];
            for (var i = 0; i < arr.length; i++) {
                var c = arr[i];
                if (c && typeof c === "object" && c.id && c.name) {
                    clean.push({
                        id: String(c.id),
                        name: String(c.name),
                        timerPresets: Array.isArray(c.timerPresets) ? c.timerPresets : [],
                        pomodoroPresets: Array.isArray(c.pomodoroPresets) ? c.pomodoroPresets : []
                    });
                }
            }
            return clean;
        }
    } catch (e) {}
    return [];
}

function findCategory(categories, catId) {
    if (!catId) return null;
    var list = Array.isArray(categories) ? categories : [];
    for (var i = 0; i < list.length; i++) {
        if (list[i].id === catId) return list[i];
    }
    return null;
}

function getCategoryName(categories, catId, uncategorizedLabel) {
    if (!catId) return uncategorizedLabel || "Unspecified";
    var found = findCategory(categories, catId);
    return found ? found.name : (uncategorizedLabel || "Unspecified");
}

function normalizeItemCat(item, categories) {
    var raw = (item && item.cat) ? String(item.cat) : "";
    if (!raw) return "";
    if (categories && !findCategory(categories, raw)) return "";
    return raw;
}

function matchesCatFilter(item, catFilter, categories) {
    if (catFilter === undefined || catFilter === null || catFilter === "__all__") {
        return true;
    }
    var itemCat = normalizeItemCat(item, categories);
    return itemCat === catFilter;
}

function getEffectiveTimerPresets(categories, catId, globalTimerPresets) {
    var cat = findCategory(categories, catId);
    if (cat && Array.isArray(cat.timerPresets) && cat.timerPresets.length > 0) {
        var clean = [];
        for (var i = 0; i < cat.timerPresets.length; i++) {
            var v = parseInt(cat.timerPresets[i], 10);
            if (!isNaN(v) && v >= 30) clean.push(v);
        }
        if (clean.length > 0) return clean;
    }
    return globalTimerPresets;
}

function getEffectivePomodoroPresets(categories, catId, globalPomodoroPresets) {
    var cat = findCategory(categories, catId);
    if (cat && Array.isArray(cat.pomodoroPresets) && cat.pomodoroPresets.length > 0) {
        var clean = [];
        for (var i = 0; i < cat.pomodoroPresets.length; i++) {
            var p = cat.pomodoroPresets[i];
            if (p && p.focus > 0 && p.brk > 0) {
                clean.push({ focus: parseInt(p.focus, 10), brk: parseInt(p.brk, 10) });
            }
        }
        if (clean.length > 0) return clean;
    }
    return globalPomodoroPresets;
}

function saveCategoryTimerPresets(categoriesJson, catId, newPresetsArr) {
    var cats = parseCategories(categoriesJson);
    for (var i = 0; i < cats.length; i++) {
        if (cats[i].id === catId) {
            cats[i].timerPresets = newPresetsArr;
            break;
        }
    }
    return JSON.stringify(cats);
}

function saveCategoryPomodoroPresets(categoriesJson, catId, newPresetsArr) {
    var cats = parseCategories(categoriesJson);
    for (var i = 0; i < cats.length; i++) {
        if (cats[i].id === catId) {
            cats[i].pomodoroPresets = newPresetsArr;
            break;
        }
    }
    return JSON.stringify(cats);
}

function addCategory(categoriesJson, rawName, baseTimerPresets, basePomoPresets) {
    var name = String(rawName || "").trim();
    if (!name) return null;
    var cats = parseCategories(categoriesJson);
    var slug = "cat_" + Date.now();
    cats.push({
        id: slug,
        name: name,
        timerPresets: Array.isArray(baseTimerPresets) ? baseTimerPresets.slice() : [1500, 2700],
        pomodoroPresets: Array.isArray(basePomoPresets) ? basePomoPresets.slice() : [{ focus: 30, brk: 5 }]
    });
    return {
        categoriesJson: JSON.stringify(cats),
        newId: slug
    };
}

function renameCategory(categoriesJson, catId, rawNewName) {
    var name = String(rawNewName || "").trim();
    if (!catId || !name) return null;
    var cats = parseCategories(categoriesJson);
    for (var i = 0; i < cats.length; i++) {
        if (cats[i].id === catId) {
            cats[i].name = name;
            return JSON.stringify(cats);
        }
    }
    return null;
}

function deleteCategory(categoriesJson, historyJson, catId) {
    if (!catId) return null;
    var cats = parseCategories(categoriesJson);
    var nextCats = [];
    for (var i = 0; i < cats.length; i++) {
        if (cats[i].id !== catId) nextCats.push(cats[i]);
    }
    // Reassign sessions of deleted category to "" (Unspecified) so zero focus history is lost
    var hist = parseHistory(historyJson);
    for (var j = 0; j < hist.length; j++) {
        if (hist[j] && hist[j].cat === catId) {
            hist[j].cat = "";
        }
    }
    return {
        categoriesJson: JSON.stringify(nextCats),
        historyJson: JSON.stringify(hist)
    };
}

// ==================== MAX RECORDS & SAVE POLICIES ====================

function getMaxSessionSec(history, modeFilter, catFilter, categories) {
    var arr = Array.isArray(history) ? history : [];
    var maxS = 0;
    for (var i = 0; i < arr.length; i++) {
        var it = arr[i];
        if (!it || !it.sec) continue;
        if (modeFilter && modeFilter !== "all" && it.mode !== modeFilter) continue;
        if (!matchesCatFilter(it, catFilter, categories)) continue;
        if (it.sec > maxS) maxS = it.sec;
    }
    return maxS;
}

function shouldSaveSession(history, categories, mode, durationSec, catId, isCompletedCountdown, saveCfg) {
    var sec = Math.floor(durationSec || 0);
    if (sec < 10) return false;
    var cfg = saveCfg || {};

    if (mode === "stopwatch") {
        var pol = cfg.stopwatchSavePolicy || "all";
        if (pol === "min_duration") {
            return sec >= Math.max(1, cfg.stopwatchMinSaveMinutes || 5) * 60;
        }
        if (pol === "beat_category_record") {
            var catMax = getMaxSessionSec(history, "stopwatch", catId || "", categories);
            return sec > catMax;
        }
        if (pol === "beat_global_record") {
            var globMax = getMaxSessionSec(history, "stopwatch", "__all__", categories);
            return sec > globMax;
        }
        return true;
    }

    // Timer or Pomodoro
    if (isCompletedCountdown) return true;
    var cdPol = cfg.countdownSavePolicy || "all";
    if (cdPol === "completed_only") return false;
    if (cdPol === "min_duration") {
        return sec >= Math.max(1, cfg.countdownMinSaveMinutes || 5) * 60;
    }
    return true;
}

function appendSession(historyJson, recordsJson, mode, durationSec, rulesConfig, catId, presetLabel, categories) {
    var sec = Math.floor(durationSec || 0);
    if (sec < 10) {
        return {
            historyJson: historyJson,
            recordsJson: recordsJson,
            saved: false,
            beatGlobalRecord: false,
            beatCategoryRecord: false,
            beatBestStreak: false,
            newStreakValue: 0
        };
    }

    var history = parseHistory(historyJson);
    var records = parseRecords(recordsJson);
    var cleanCat = catId ? String(catId) : "";

    // Pre-insert benchmarks for achievement notifications
    var prevGlobalModeMax = getMaxSessionSec(history, mode, "__all__", categories);
    if (mode === "stopwatch" && records.stopwatchMaxSec > prevGlobalModeMax) {
        prevGlobalModeMax = records.stopwatchMaxSec;
    }
    var prevGlobalAnyMax = getMaxSessionSec(history, "all", "__all__", categories);
    if (records.stopwatchMaxSec > prevGlobalAnyMax) prevGlobalAnyMax = records.stopwatchMaxSec;

    var prevCatMax = getMaxSessionSec(history, mode, cleanCat, categories);
    var prevCatStreakStats = computeModeStats(history, records, mode, rulesConfig, cleanCat, categories);
    var prevBestStreak = prevCatStreakStats.bestStreak;

    var now = new Date();
    var entry = {
        ts: now.getTime(),
        day: dateToKey(now),
        mode: mode,
        sec: sec,
        cat: cleanCat,
        preset: presetLabel ? String(presetLabel) : ""
    };
    history.push(entry);
    if (history.length > 2500) {
        history = history.slice(history.length - 2500);
    }

    if (mode === "stopwatch" && sec > records.stopwatchMaxSec) {
        records.stopwatchMaxSec = sec;
    }

    // Recompute best streaks across modes (global)
    var modes = ["all", "timer", "pomodoro", "stopwatch"];
    for (var i = 0; i < modes.length; i++) {
        var m = modes[i];
        var stats = computeModeStats(history, records, m, rulesConfig, "__all__", categories);
        if (m === "all" && stats.bestStreak > records.bestStreakAll) records.bestStreakAll = stats.bestStreak;
        if (m === "timer" && stats.bestStreak > records.bestStreakTimer) records.bestStreakTimer = stats.bestStreak;
        if (m === "pomodoro" && stats.bestStreak > records.bestStreakPomodoro) records.bestStreakPomodoro = stats.bestStreak;
        if (m === "stopwatch" && stats.bestStreak > records.bestStreakStopwatch) records.bestStreakStopwatch = stats.bestStreak;
    }

    var postCatStreakStats = computeModeStats(history, records, mode, rulesConfig, cleanCat, categories);
    var beatGlobal = (prevGlobalAnyMax > 0 && sec > prevGlobalAnyMax);
    var beatCat = (prevCatMax > 0 && sec > prevCatMax);
    var beatStreak = (prevBestStreak > 0 && postCatStreakStats.currentStreak > prevBestStreak);

    return {
        historyJson: JSON.stringify(history),
        recordsJson: JSON.stringify(records),
        saved: true,
        beatGlobalRecord: beatGlobal,
        beatCategoryRecord: beatCat,
        beatBestStreak: beatStreak,
        newStreakValue: postCatStreakStats.currentStreak
    };
}

// ==================== STREAK & ANALYTICS COMPUTATION ====================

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
        return maxSingleMin >= (cfg.stopwatchStreakExtendedMin || 40);
    }
    if (bucket.byMode) {
        if (dayQualifies(bucket.byMode.timer, "timer", cfg)) return true;
        if (dayQualifies(bucket.byMode.pomodoro, "pomodoro", cfg)) return true;
        if (dayQualifies(bucket.byMode.stopwatch, "stopwatch", cfg)) return true;
    }
    return minTotal >= (cfg.timerStreakMinMinutes || 20);
}

function buildBuckets(history, modeFilter, catFilter, categories) {
    var map = {};
    for (var i = 0; i < history.length; i++) {
        var item = history[i];
        if (!item || !item.day || !item.sec) continue;
        if (modeFilter !== "all" && item.mode !== modeFilter) continue;
        if (!matchesCatFilter(item, catFilter, categories)) continue;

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

function computeModeStats(history, records, modeFilter, cfg, catFilter, categories) {
    var effCat = (catFilter === undefined || catFilter === null) ? "__all__" : catFilter;
    var buckets = buildBuckets(history, modeFilter, effCat, categories);
    var now = new Date();
    now.setHours(12, 0, 0, 0);
    var todayKey = dateToKey(now);
    var todayBucket = buckets[todayKey] || { totalSec: 0, maxSec: 0, count: 0 };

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
    if (records && effCat === "__all__") {
        if (modeFilter === "timer") storedBest = records.bestStreakTimer || 0;
        else if (modeFilter === "pomodoro") storedBest = records.bestStreakPomodoro || 0;
        else if (modeFilter === "stopwatch") storedBest = records.bestStreakStopwatch || 0;
        else storedBest = records.bestStreakAll || 0;
    }

    var catMaxSec = getMaxSessionSec(history, modeFilter, effCat, categories);
    var swRecordSec = getMaxSessionSec(history, "stopwatch", effCat, categories);
    if (effCat === "__all__" && records && (records.stopwatchMaxSec || 0) > swRecordSec) {
        swRecordSec = records.stopwatchMaxSec;
        if ((modeFilter === "stopwatch" || modeFilter === "all") && records.stopwatchMaxSec > catMaxSec) {
            catMaxSec = records.stopwatchMaxSec;
        }
    }

    return {
        currentStreak: currentStreak,
        bestStreak: Math.max(bestRun, currentStreak, storedBest),
        todayMinutes: Math.round(todayBucket.totalSec / 60),
        todaySessions: todayBucket.count,
        todayQualified: dayQualifies(buckets[todayKey], modeFilter, cfg),
        maxSessionSec: catMaxSec,
        stopwatchRecordSec: swRecordSec
    };
}

function computeCategoryBreakdown(history, categories, modeFilter, uncategorizedLabel) {
    var cats = Array.isArray(categories) ? categories : [];
    var orderIds = [""];
    var map = {};
    map[""] = { id: "", name: uncategorizedLabel || "Unspecified", totalSec: 0, maxSec: 0, count: 0 };

    for (var c = 0; c < cats.length; c++) {
        var cid = cats[c].id;
        orderIds.push(cid);
        map[cid] = { id: cid, name: cats[c].name, totalSec: 0, maxSec: 0, count: 0 };
    }

    var globalTotalSec = 0;
    var globalMaxSec = 0;
    var arr = Array.isArray(history) ? history : [];

    for (var i = 0; i < arr.length; i++) {
        var it = arr[i];
        if (!it || !it.sec) continue;
        if (modeFilter && modeFilter !== "all" && it.mode !== modeFilter) continue;
        var k = normalizeItemCat(it, cats);
        if (!map[k]) k = "";
        map[k].totalSec += it.sec;
        if (it.sec > map[k].maxSec) map[k].maxSec = it.sec;
        map[k].count += 1;

        globalTotalSec += it.sec;
        if (it.sec > globalMaxSec) globalMaxSec = it.sec;
    }

    var rows = [];
    for (var r = 0; r < orderIds.length; r++) {
        rows.push(map[orderIds[r]]);
    }

    return {
        rows: rows,
        globalTotalSec: globalTotalSec,
        globalMaxSec: globalMaxSec
    };
}

function computeModeUsageSummary(history, categories, modeFilter, activeCatId, uncategorizedLabel, formatDurFn) {
    var cats = Array.isArray(categories) ? categories : [];
    var arr = Array.isArray(history) ? history : [];
    var totalModeSec = 0;
    var activeCatSec = 0;
    var globalMaxSec = 0;
    var activeCatMaxSec = 0;
    var catTotals = {};
    var presetCounts = {};

    var cleanActive = activeCatId ? String(activeCatId) : "";

    for (var i = 0; i < arr.length; i++) {
        var it = arr[i];
        if (!it || !it.sec) continue;
        if (modeFilter && modeFilter !== "all" && it.mode !== modeFilter) continue;

        totalModeSec += it.sec;
        if (it.sec > globalMaxSec) globalMaxSec = it.sec;

        var ic = normalizeItemCat(it, cats);
        if (ic === cleanActive) {
            activeCatSec += it.sec;
            if (it.sec > activeCatMaxSec) activeCatMaxSec = it.sec;
        }

        catTotals[ic] = (catTotals[ic] || 0) + it.sec;

        var pKey = it.preset ? String(it.preset) : (formatDurFn ? formatDurFn(it.sec, false) : "");
        if (pKey) {
            presetCounts[pKey] = (presetCounts[pKey] || 0) + 1;
        }
    }

    var topCatId = null;
    var topCatSec = 0;
    var catKeys = Object.keys(catTotals);
    for (var j = 0; j < catKeys.length; j++) {
        var ck = catKeys[j];
        if (catTotals[ck] > topCatSec) {
            topCatSec = catTotals[ck];
            topCatId = ck;
        }
    }

    var topPreset = "";
    var topPresetCount = 0;
    var pKeys = Object.keys(presetCounts);
    for (var p = 0; p < pKeys.length; p++) {
        var pk = pKeys[p];
        if (presetCounts[pk] > topPresetCount) {
            topPresetCount = presetCounts[pk];
            topPreset = pk;
        }
    }

    return {
        totalModeSec: totalModeSec,
        activeCatSec: activeCatSec,
        globalMaxSec: globalMaxSec,
        activeCatMaxSec: activeCatMaxSec,
        topCategoryName: topCatId !== null ? getCategoryName(cats, topCatId, uncategorizedLabel) : "",
        topPresetLabel: topPreset
    };
}

// ==================== CHART SERIES (DAILY & PER-SESSION) ====================

function buildDailySeries(history, modeFilter, windowDays, metric, cfg, catFilter, categories) {
    var win = Math.max(7, windowDays || 14);
    var effCat = (catFilter === undefined || catFilter === null) ? "__all__" : catFilter;
    var buckets = buildBuckets(history, modeFilter, effCat, categories);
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
        nonZeroCount: nonZeroCount,
        isPerSession: false
    };
}

// Per-session scatter points (ideal for Stopwatch: 1 dot per completed session + regression over session progression)
function buildSessionSeries(history, modeFilter, maxSessions, cfg, catFilter, categories) {
    var limit = Math.max(5, maxSessions || 20);
    var effCat = (catFilter === undefined || catFilter === null) ? "__all__" : catFilter;
    var arr = Array.isArray(history) ? history : [];
    var filtered = [];

    for (var i = 0; i < arr.length; i++) {
        var it = arr[i];
        if (!it || !it.sec || !it.day) continue;
        if (modeFilter && modeFilter !== "all" && it.mode !== modeFilter) continue;
        if (!matchesCatFilter(it, effCat, categories)) continue;
        filtered.push(it);
    }

    filtered.sort(function(a, b) {
        if (a.day !== b.day) return a.day < b.day ? -1 : 1;
        return (a.ts || 0) - (b.ts || 0);
    });

    if (filtered.length > limit) {
        filtered = filtered.slice(filtered.length - limit);
    }

    var points = [];
    var swExtMin = cfg ? (cfg.stopwatchStreakExtendedMin || 40) : 40;
    var timerMin = cfg ? (cfg.timerStreakMinMinutes || 20) : 20;

    for (var j = 0; j < filtered.length; j++) {
        var s = filtered[j];
        var mins = Math.round((s.sec / 60.0) * 10) / 10;
        var parts = String(s.day).split("-");
        var shortDate = parts.length === 3 ? (parts[2] + "/" + parts[1]) : ("#" + (j + 1));
        var qual = (s.mode === "stopwatch")
            ? (mins >= swExtMin)
            : (mins >= timerMin);
        points.push({
            x: j,
            dayKey: s.day,
            label: "#" + (j + 1) + " (" + shortDate + ")",
            y: mins,
            qualified: qual
        });
    }

    return {
        points: points,
        nonZeroCount: points.length,
        isPerSession: true
    };
}

function generateSampleHistory() {
    var now = new Date();
    now.setHours(15, 0, 0, 0);
    var sample = [];
    var baseMins = [20, 25, 0, 30, 38, 35, 45, 42, 50, 55, 48, 60, 65, 72];
    var modes = ["timer", "pomodoro", "stopwatch"];
    var sampleCats = ["study", "coding", "reading", "practice", ""];
    for (var i = 13; i >= 0; i--) {
        var mins = baseMins[13 - i];
        if (mins <= 0) continue;
        var d = new Date(now.getTime());
        d.setDate(d.getDate() - i);
        var dayKey = dateToKey(d);
        var catId = sampleCats[(13 - i) % sampleCats.length];
        if (mins >= 45) {
            sample.push({ ts: d.getTime(), day: dayKey, mode: "stopwatch", sec: Math.round(mins * 0.65 * 60), cat: catId, preset: "" });
            sample.push({ ts: d.getTime() + 3600000, day: dayKey, mode: "pomodoro", sec: Math.round(mins * 0.35 * 60), cat: catId, preset: "30:00 | 05:00" });
        } else {
            var m = modes[(13 - i) % modes.length];
            sample.push({ ts: d.getTime(), day: dayKey, mode: m, sec: mins * 60, cat: catId, preset: m === "timer" ? "25:00" : "" });
        }
    }
    return sample;
}

// ==================== HISTORY LIST & MANUAL CRUD ====================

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

function recalculateRecordsFromHistory(history, rulesConfig, categories) {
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
    zeroRec.bestStreakAll = computeModeStats(history, null, "all", rulesConfig, "__all__", categories).bestStreak;
    zeroRec.bestStreakTimer = computeModeStats(history, null, "timer", rulesConfig, "__all__", categories).bestStreak;
    zeroRec.bestStreakPomodoro = computeModeStats(history, null, "pomodoro", rulesConfig, "__all__", categories).bestStreak;
    zeroRec.bestStreakStopwatch = computeModeStats(history, null, "stopwatch", rulesConfig, "__all__", categories).bestStreak;
    return zeroRec;
}

function buildHistoryList(history, modeFilter, sortMode, catFilter, categories) {
    var list = [];
    var arr = Array.isArray(history) ? history : [];
    var effCat = (catFilter === undefined || catFilter === null) ? "__all__" : catFilter;

    for (var i = 0; i < arr.length; i++) {
        var item = arr[i];
        if (!item || !item.day || !item.sec) continue;
        if (modeFilter && modeFilter !== "all" && item.mode !== modeFilter) continue;
        if (!matchesCatFilter(item, effCat, categories)) continue;

        list.push({
            origIndex: i,
            ts: item.ts || 0,
            day: item.day,
            mode: item.mode || "timer",
            sec: item.sec,
            cat: normalizeItemCat(item, categories),
            preset: item.preset || ""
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
        if (a.day !== b.day) return a.day > b.day ? -1 : 1;
        return b.ts - a.ts;
    });

    return list;
}

function addManualSession(historyJson, mode, dayKey, durationSec, rulesConfig, catId, categories) {
    var sec = Math.max(10, Math.floor(durationSec || 0));
    var history = parseHistory(historyJson);
    var cleanDay = normalizeDayKey(dayKey);
    var validMode = (mode === "pomodoro" || mode === "stopwatch") ? mode : "timer";
    history.push({
        ts: dayKeyToTimestamp(cleanDay, null),
        day: cleanDay,
        mode: validMode,
        sec: sec,
        cat: catId ? String(catId) : "",
        preset: ""
    });
    if (history.length > 2500) {
        history = history.slice(history.length - 2500);
    }
    var records = recalculateRecordsFromHistory(history, rulesConfig, categories);
    return {
        historyJson: JSON.stringify(history),
        recordsJson: JSON.stringify(records)
    };
}

function updateSessionAt(historyJson, origIndex, newMode, newDayKey, newDurationSec, rulesConfig, newCatId, categories) {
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
        sec: sec,
        cat: newCatId !== undefined ? String(newCatId || "") : (prev.cat || ""),
        preset: prev.preset || ""
    };
    var records = recalculateRecordsFromHistory(history, rulesConfig, categories);
    return {
        historyJson: JSON.stringify(history),
        recordsJson: JSON.stringify(records)
    };
}

function deleteSessionAt(historyJson, origIndex, rulesConfig, categories) {
    var history = parseHistory(historyJson);
    if (origIndex < 0 || origIndex >= history.length) {
        return null;
    }
    history.splice(origIndex, 1);
    var records = recalculateRecordsFromHistory(history, rulesConfig, categories);
    return {
        historyJson: JSON.stringify(history),
        recordsJson: JSON.stringify(records)
    };
}
