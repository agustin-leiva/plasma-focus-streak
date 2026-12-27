.pragma library

// Shared cross-instance state bus and atomic file-sync helper (pure QML/JS).
// - In-process (multiple widgets inside plasmashell): instant synchronous fan-out (0 ms, zero subprocesses).
// - Cross-process (plasmashell <-> plasmawindowed): two separate atomic JSON files under
//   ${XDG_DATA_HOME:-$HOME/.local/share}/io.github.agustin-arg.focustimerstreaks/:
//     1) shared_data.json    (history, records, categories, presets)
//     2) shared_runtime.json (live timer/pomodoro/stopwatch state, active mode categories, ownerId, finishEventId)
// - Separating data and runtime ensures live clock updates never overwrite history edits.
// - Chunked base64 writes keep every shell command well below Linux MAX_ARG_STRLEN (128 KB).

var APP_DIR_NAME = "io.github.agustin-arg.focustimerstreaks";
var DATA_FILE = "shared_data.json";
var RUNTIME_FILE = "shared_runtime.json";
var B64_CHUNK_SIZE = 32768;

var EMPTY_RECORDS = {
    stopwatchMaxSec: 0,
    bestStreakTimer: 0,
    bestStreakPomodoro: 0,
    bestStreakStopwatch: 0,
    bestStreakAll: 0
};

var DATA_KEYS = [
    "sessionsHistoryJson",
    "recordsJson",
    "categoriesJson",
    "timerPresetsJson",
    "pomodoroPresetsJson"
];

var RUNTIME_CAT_KEYS = [
    "timerCategoryId",
    "pomodoroCategoryId",
    "stopwatchCategoryId",
    "activeCategoryId"
];

// Shared in-memory singleton state (per QQmlEngine)
var initialized = false;
var diskLoaded = false;
var dataState = null;       // { rev, updatedAtMs, updatedBy, data: { ... } }
var runtimeState = null;    // { rev, updatedAtMs, updatedBy, runtime: { ... } }
var processedFinishIds = {};
var processedFinishOrder = [];

var subscribers = [];       // [{ id, onData, onRuntime, onDiskLoaded }]
var ioHostId = "";          // Elected single poller/writer instance in this process
var ioCallbacks = null;     // { exec(tag, cmd) } provided by the elected host

var dataStatSig = "";
var runtimeStatSig = "";
var dataWriteBusy = false;
var dataWritePending = false;
var runtimeWriteBusy = false;
var runtimeWritePending = false;
var dataReadBusy = false;
var runtimeReadBusy = false;
var pollBusy = false;

var dataChunkQueue = [];    // Remaining chunk commands for current atomic data write
var dataChunkToken = "";
var runtimeChunkQueue = [];
var runtimeChunkToken = "";

var nextSeq = 1;

function makeInstanceId() {
    var id = "inst_" + Date.now() + "_" + nextSeq + "_" + Math.floor(Math.random() * 100000);
    nextSeq += 1;
    return id;
}

function defaultDataPayload() {
    return {
        sessionsHistoryJson: "[]",
        recordsJson: JSON.stringify(EMPTY_RECORDS),
        categoriesJson: "[]",
        timerPresetsJson: "[900,1500,2700,3600]",
        pomodoroPresetsJson: "[{\"focus\":25,\"brk\":5},{\"focus\":30,\"brk\":5},{\"focus\":50,\"brk\":10},{\"focus\":90,\"brk\":20}]"
    };
}

function cloneObj(obj) {
    var out = {};
    if (!obj || typeof obj !== "object") return out;
    var keys = Object.keys(obj);
    for (var i = 0; i < keys.length; i++) {
        out[keys[i]] = obj[keys[i]];
    }
    return out;
}

function isNewerEnvelope(incoming, current) {
    if (!incoming || typeof incoming !== "object") return false;
    if (!current || typeof current !== "object") return true;
    var inRev = parseInt(incoming.rev, 10) || 0;
    var curRev = parseInt(current.rev, 10) || 0;
    if (inRev !== curRev) return inRev > curRev;
    var inTs = Number(incoming.updatedAtMs) || 0;
    var curTs = Number(current.updatedAtMs) || 0;
    if (inTs !== curTs) return inTs > curTs;
    return String(incoming.updatedBy || "") > String(current.updatedBy || "");
}

function parseEnvelope(rawText, sectionKey) {
    if (!rawText) return null;
    var trimmed = String(rawText).trim();
    if (!trimmed || trimmed === "MISSING") return null;
    try {
        var obj = JSON.parse(trimmed);
        if (!obj || typeof obj !== "object") return null;
        if (!obj[sectionKey] || typeof obj[sectionKey] !== "object") return null;
        return {
            formatVersion: obj.formatVersion || 1,
            rev: parseInt(obj.rev, 10) || 0,
            updatedAtMs: Number(obj.updatedAtMs) || 0,
            updatedBy: String(obj.updatedBy || ""),
            payload: obj[sectionKey]
        };
    } catch (e) {
        return null;
    }
}

function serializeEnvelope(env, sectionKey) {
    var out = {
        formatVersion: 1,
        rev: env.rev,
        updatedAtMs: env.updatedAtMs,
        updatedBy: env.updatedBy
    };
    out[sectionKey] = env.payload;
    return JSON.stringify(out);
}

// ==================== FINISH EVENT DEDUPLICATION ====================

function recordFinishId(eventId) {
    if (!eventId) return;
    if (!processedFinishIds[eventId]) {
        processedFinishIds[eventId] = true;
        processedFinishOrder.push(eventId);
        if (processedFinishOrder.length > 64) {
            var old = processedFinishOrder.shift();
            delete processedFinishIds[old];
        }
    }
}

function claimFinishEvent(eventId) {
    if (!eventId) return true;
    if (processedFinishIds[eventId]) return false;
    if (runtimeState && runtimeState.payload && runtimeState.payload.lastFinishEventId === eventId) {
        recordFinishId(eventId);
        return false;
    }
    recordFinishId(eventId);
    return true;
}

function hasProcessedFinish(eventId) {
    if (!eventId) return false;
    if (processedFinishIds[eventId]) return true;
    if (runtimeState && runtimeState.payload && runtimeState.payload.lastFinishEventId === eventId) {
        recordFinishId(eventId);
        return true;
    }
    return false;
}

// ==================== MERGE HELPERS (FIRST-TIME MIGRATION) ====================

function parseJsonSafe(raw, fallback) {
    try {
        var parsed = JSON.parse(raw || "");
        if (parsed !== null && parsed !== undefined) return parsed;
    } catch (e) {}
    return fallback;
}

function hasMeaningfulLocalData(localData) {
    if (!localData) return false;
    var hist = parseJsonSafe(localData.sessionsHistoryJson, []);
    if (Array.isArray(hist) && hist.length > 0) return true;
    var cats = parseJsonSafe(localData.categoriesJson, []);
    if (Array.isArray(cats) && cats.length > 0) return true;
    var rec = parseJsonSafe(localData.recordsJson, EMPTY_RECORDS);
    if (rec && ((rec.stopwatchMaxSec || 0) > 0 || (rec.bestStreakAll || 0) > 0
        || (rec.bestStreakTimer || 0) > 0 || (rec.bestStreakPomodoro || 0) > 0
        || (rec.bestStreakStopwatch || 0) > 0)) {
        return true;
    }
    return false;
}

function mergeLocalIntoSharedData(baseData, localData) {
    var base = baseData ? cloneObj(baseData) : defaultDataPayload();
    var local = localData || {};

    // 1. Merge categories by id (keep shared name/presets on collision, append any missing local category)
    var baseCats = parseJsonSafe(base.categoriesJson, []);
    var localCats = parseJsonSafe(local.categoriesJson, []);
    if (!Array.isArray(baseCats)) baseCats = [];
    if (!Array.isArray(localCats)) localCats = [];
    var catSeen = {};
    var mergedCats = [];
    for (var i = 0; i < baseCats.length; i++) {
        var bc = baseCats[i];
        if (bc && bc.id) {
            catSeen[bc.id] = true;
            mergedCats.push(bc);
        }
    }
    var changed = false;
    for (var j = 0; j < localCats.length; j++) {
        var lc = localCats[j];
        if (lc && lc.id && !catSeen[lc.id]) {
            catSeen[lc.id] = true;
            mergedCats.push(lc);
            changed = true;
        }
    }
    base.categoriesJson = JSON.stringify(mergedCats);

    // 2. Merge session history (dedupe by ts + mode + sec)
    var baseHist = parseJsonSafe(base.sessionsHistoryJson, []);
    var localHist = parseJsonSafe(local.sessionsHistoryJson, []);
    if (!Array.isArray(baseHist)) baseHist = [];
    if (!Array.isArray(localHist)) localHist = [];
    var sessSeen = {};
    var mergedHist = [];
    for (var a = 0; a < baseHist.length; a++) {
        var sa = baseHist[a];
        if (!sa || !sa.ts) continue;
        var ka = sa.ts + "_" + sa.mode + "_" + sa.sec;
        if (!sessSeen[ka]) {
            sessSeen[ka] = true;
            mergedHist.push(sa);
        }
    }
    for (var b = 0; b < localHist.length; b++) {
        var sb = localHist[b];
        if (!sb || !sb.ts) continue;
        var kb = sb.ts + "_" + sb.mode + "_" + sb.sec;
        if (!sessSeen[kb]) {
            sessSeen[kb] = true;
            mergedHist.push(sb);
            changed = true;
        }
    }
    mergedHist.sort(function(x, y) { return (x.ts || 0) - (y.ts || 0); });
    if (mergedHist.length > 2500) {
        mergedHist = mergedHist.slice(mergedHist.length - 2500);
    }
    base.sessionsHistoryJson = JSON.stringify(mergedHist);

    // 3. Merge records taking element-wise maximum
    var br = parseJsonSafe(base.recordsJson, EMPTY_RECORDS);
    var lr = parseJsonSafe(local.recordsJson, EMPTY_RECORDS);
    var mergedRec = {
        stopwatchMaxSec: Math.max((br && br.stopwatchMaxSec) || 0, (lr && lr.stopwatchMaxSec) || 0),
        bestStreakTimer: Math.max((br && br.bestStreakTimer) || 0, (lr && lr.bestStreakTimer) || 0),
        bestStreakPomodoro: Math.max((br && br.bestStreakPomodoro) || 0, (lr && lr.bestStreakPomodoro) || 0),
        bestStreakStopwatch: Math.max((br && br.bestStreakStopwatch) || 0, (lr && lr.bestStreakStopwatch) || 0),
        bestStreakAll: Math.max((br && br.bestStreakAll) || 0, (lr && lr.bestStreakAll) || 0)
    };
    if (JSON.stringify(mergedRec) !== JSON.stringify(br || EMPTY_RECORDS)) {
        changed = true;
    }
    base.recordsJson = JSON.stringify(mergedRec);

    // 4. Preserve presets if shared was empty/missing
    if (!baseData) {
        if (local.timerPresetsJson) base.timerPresetsJson = local.timerPresetsJson;
        if (local.pomodoroPresetsJson) base.pomodoroPresetsJson = local.pomodoroPresetsJson;
        changed = true;
    }

    return {
        data: base,
        changed: changed
    };
}

// ==================== SUBSCRIBER BUS & HOST ELECTION ====================

function subscribe(id, callbacks) {
    for (var i = 0; i < subscribers.length; i++) {
        if (subscribers[i].id === id) {
            subscribers[i].callbacks = callbacks;
            return;
        }
    }
    subscribers.push({ id: id, callbacks: callbacks });
    if (!ioHostId) {
        electNewHost();
    }
    // If disk already loaded for an earlier subscriber, notify this latecomer immediately
    if (diskLoaded && callbacks.onDiskLoaded) {
        callbacks.onDiskLoaded(dataState, runtimeState);
    }
}

function unsubscribe(id) {
    for (var i = subscribers.length - 1; i >= 0; i--) {
        if (subscribers[i].id === id) {
            subscribers.splice(i, 1);
        }
    }
    if (ioHostId === id) {
        ioHostId = "";
        ioCallbacks = null;
        // Clear busy flags owned by dead host so the new host can resume polling/writing cleanly
        pollBusy = false;
        dataReadBusy = false;
        runtimeReadBusy = false;
        dataWriteBusy = false;
        runtimeWriteBusy = false;
        dataChunkQueue = [];
        runtimeChunkQueue = [];
        electNewHost();
    }
}

function electNewHost() {
    if (subscribers.length === 0) return;
    ioHostId = subscribers[0].id;
    ioCallbacks = subscribers[0].callbacks;
    if (ioCallbacks && ioCallbacks.onHostChanged) {
        ioCallbacks.onHostChanged(true);
    }
    if (!initialized && ioCallbacks && ioCallbacks.exec) {
        initialized = true;
        startInitialLoad();
    } else if (diskLoaded && (dataWritePending || runtimeWritePending)) {
        if (dataWritePending) flushDataWrite();
        if (runtimeWritePending) flushRuntimeWrite();
    }
}

function isHost(id) {
    return ioHostId === id;
}

function isDiskLoaded() {
    return diskLoaded;
}

function getDataState() {
    return dataState;
}

function getRuntimeState() {
    return runtimeState;
}

function notifyData(env, senderId) {
    for (var i = 0; i < subscribers.length; i++) {
        var sub = subscribers[i];
        if (sub.id === senderId) continue;
        if (sub.callbacks && sub.callbacks.onData) {
            sub.callbacks.onData(env);
        }
    }
}

function notifyRuntime(env, senderId) {
    for (var i = 0; i < subscribers.length; i++) {
        var sub = subscribers[i];
        if (sub.id === senderId) continue;
        if (sub.callbacks && sub.callbacks.onRuntime) {
            sub.callbacks.onRuntime(env);
        }
    }
}

function notifyDiskLoaded() {
    for (var i = 0; i < subscribers.length; i++) {
        var sub = subscribers[i];
        if (sub.callbacks && sub.callbacks.onDiskLoaded) {
            sub.callbacks.onDiskLoaded(dataState, runtimeState);
        }
    }
}

// ==================== PUBLISH FROM AN INSTANCE ====================

function publishDataPatch(senderId, patch) {
    var base = (dataState && dataState.payload) ? cloneObj(dataState.payload) : defaultDataPayload();
    var anyChanged = false;
    var keys = Object.keys(patch || {});
    for (var i = 0; i < keys.length; i++) {
        var k = keys[i];
        if (patch[k] !== undefined && base[k] !== patch[k]) {
            base[k] = patch[k];
            anyChanged = true;
        }
    }
    if (!anyChanged && dataState !== null) {
        return dataState;
    }
    var nextRev = dataState ? ((dataState.rev || 0) + 1) : 1;
    dataState = {
        formatVersion: 1,
        rev: nextRev,
        updatedAtMs: Date.now(),
        updatedBy: senderId,
        payload: base
    };
    notifyData(dataState, senderId);
    queueDataWrite();
    return dataState;
}

function publishRuntime(senderId, runtimePayload) {
    var nextPayload = cloneObj(runtimePayload);
    if (nextPayload.lastFinishEventId) {
        recordFinishId(nextPayload.lastFinishEventId);
    } else if (runtimeState && runtimeState.payload && runtimeState.payload.lastFinishEventId) {
        nextPayload.lastFinishEventId = runtimeState.payload.lastFinishEventId;
    }
    var nextRev = runtimeState ? ((runtimeState.rev || 0) + 1) : 1;
    runtimeState = {
        formatVersion: 1,
        rev: nextRev,
        updatedAtMs: Date.now(),
        updatedBy: senderId,
        payload: nextPayload
    };
    notifyRuntime(runtimeState, senderId);
    queueRuntimeWrite();
    return runtimeState;
}

// ==================== SHELL COMMAND BUILDERS ====================

function dirExpr() {
    return "d=\"${XDG_DATA_HOME:-$HOME/.local/share}/" + APP_DIR_NAME + "\"";
}

function buildStatBothCmd() {
    return dirExpr() + "; "
        + "stat -c '%y:%s:%i' \"$d/" + DATA_FILE + "\" 2>/dev/null || echo 'MISSING'; "
        + "stat -c '%y:%s:%i' \"$d/" + RUNTIME_FILE + "\" 2>/dev/null || echo 'MISSING'";
}

function buildReadFileCmd(fileName) {
    return dirExpr() + "; "
        + "if [ -f \"$d/" + fileName + "\" ]; then "
        + "stat -c '%y:%s:%i' \"$d/" + fileName + "\"; "
        + "printf '\\n__SPLIT__\\n'; "
        + "cat -- \"$d/" + fileName + "\"; "
        + "else echo 'MISSING'; fi";
}

function buildAtomicChunkCommands(fileName, jsonStr, token) {
    var b64 = utf8ToBase64(jsonStr);
    var cmds = [];
    var b64Tmp = "$d/." + fileName + "." + token + ".b64";
    var outTmp = "$d/." + fileName + "." + token + ".tmp";
    var dst = "$d/" + fileName;

    if (b64.length <= B64_CHUNK_SIZE) {
        cmds.push(
            dirExpr() + " && mkdir -p \"$d\" && "
            + "printf '%s' '" + b64 + "' | base64 -d > \"" + outTmp + "\" && "
            + "mv -f \"" + outTmp + "\" \"" + dst + "\" && "
            + "stat -c '%y:%s:%i' \"" + dst + "\""
        );
        return cmds;
    }

    var idx = 0;
    while (idx < b64.length) {
        var piece = b64.substring(idx, idx + B64_CHUNK_SIZE);
        var redir = (idx === 0) ? ">" : ">>";
        var prefix = (idx === 0) ? (dirExpr() + " && mkdir -p \"$d\" && ") : (dirExpr() + " && ");
        cmds.push(prefix + "printf '%s' '" + piece + "' " + redir + " \"" + b64Tmp + "\"");
        idx += B64_CHUNK_SIZE;
    }
    cmds.push(
        dirExpr() + " && base64 -d \"" + b64Tmp + "\" > \"" + outTmp + "\" && "
        + "rm -f \"" + b64Tmp + "\" && mv -f \"" + outTmp + "\" \"" + dst + "\" && "
        + "stat -c '%y:%s:%i' \"" + dst + "\""
    );
    return cmds;
}

// ==================== ASYNC IO STATE MACHINE ====================

function execOnHost(tag, cmd) {
    if (!ioCallbacks || !ioCallbacks.exec) return false;
    ioCallbacks.exec(tag, cmd);
    return true;
}

function startInitialLoad() {
    dataReadBusy = true;
    runtimeReadBusy = true;
    execOnHost("read_data_init", buildReadFileCmd(DATA_FILE));
    execOnHost("read_runtime_init", buildReadFileCmd(RUNTIME_FILE));
}

function requestPoll(id) {
    if (ioHostId !== id) return;
    if (!diskLoaded || pollBusy || dataReadBusy || runtimeReadBusy) return;
    pollBusy = true;
    execOnHost("poll_stat", buildStatBothCmd());
}

function queueDataWrite() {
    if (!ioCallbacks || !ioCallbacks.exec) {
        dataWritePending = true;
        return;
    }
    if (dataWriteBusy) {
        dataWritePending = true;
        return;
    }
    flushDataWrite();
}

function flushDataWrite() {
    if (!dataState || dataWriteBusy || !ioCallbacks || !ioCallbacks.exec) return;
    dataWriteBusy = true;
    dataWritePending = false;
    dataChunkToken = "d" + Date.now() + "_" + Math.floor(Math.random() * 9999);
    var jsonStr = serializeEnvelope(dataState, "data");
    dataChunkQueue = buildAtomicChunkCommands(DATA_FILE, jsonStr, dataChunkToken);
    runNextDataChunk();
}

function runNextDataChunk() {
    if (dataChunkQueue.length === 0) {
        dataWriteBusy = false;
        if (dataWritePending) flushDataWrite();
        return;
    }
    var cmd = dataChunkQueue.shift();
    var isFinal = (dataChunkQueue.length === 0);
    execOnHost(isFinal ? "write_data_final" : "write_data_chunk", cmd);
}

function queueRuntimeWrite() {
    if (!ioCallbacks || !ioCallbacks.exec) {
        runtimeWritePending = true;
        return;
    }
    if (runtimeWriteBusy) {
        runtimeWritePending = true;
        return;
    }
    flushRuntimeWrite();
}

function flushRuntimeWrite() {
    if (!runtimeState || runtimeWriteBusy || !ioCallbacks || !ioCallbacks.exec) return;
    runtimeWriteBusy = true;
    runtimeWritePending = false;
    runtimeChunkToken = "r" + Date.now() + "_" + Math.floor(Math.random() * 9999);
    var jsonStr = serializeEnvelope(runtimeState, "runtime");
    runtimeChunkQueue = buildAtomicChunkCommands(RUNTIME_FILE, jsonStr, runtimeChunkToken);
    runNextRuntimeChunk();
}

function runNextRuntimeChunk() {
    if (runtimeChunkQueue.length === 0) {
        runtimeWriteBusy = false;
        if (runtimeWritePending) flushRuntimeWrite();
        return;
    }
    var cmd = runtimeChunkQueue.shift();
    var isFinal = (runtimeChunkQueue.length === 0);
    execOnHost(isFinal ? "write_runtime_final" : "write_runtime_chunk", cmd);
}

function splitStatAndBody(stdoutText) {
    var s = String(stdoutText || "");
    if (s.trim() === "MISSING" || s.trim() === "") {
        return { missing: true, sig: "MISSING", body: "" };
    }
    var sep = "\n__SPLIT__\n";
    var idx = s.indexOf(sep);
    if (idx < 0) {
        return { missing: true, sig: "MISSING", body: "" };
    }
    return {
        missing: false,
        sig: s.substring(0, idx).trim(),
        body: s.substring(idx + sep.length)
    };
}

function handleExecResult(tag, exitCode, stdoutText) {
    if (tag === "read_data_init" || tag === "read_data") {
        dataReadBusy = false;
        if (exitCode === 0) {
            var parsed = splitStatAndBody(stdoutText);
            if (parsed.missing) {
                if (tag === "read_data_init") dataStatSig = "MISSING";
            } else {
                dataStatSig = parsed.sig;
                var env = parseEnvelope(parsed.body, "data");
                if (env && isNewerEnvelope(env, dataState)) {
                    dataState = env;
                    if (diskLoaded) {
                        notifyData(dataState, "");
                    }
                }
            }
        }
        if (tag === "read_data_init" && !dataReadBusy && !runtimeReadBusy && !diskLoaded) {
            diskLoaded = true;
            notifyDiskLoaded();
        }
        return;
    }

    if (tag === "read_runtime_init" || tag === "read_runtime") {
        runtimeReadBusy = false;
        if (exitCode === 0) {
            var rParsed = splitStatAndBody(stdoutText);
            if (rParsed.missing) {
                if (tag === "read_runtime_init") runtimeStatSig = "MISSING";
            } else {
                runtimeStatSig = rParsed.sig;
                var rEnv = parseEnvelope(rParsed.body, "runtime");
                if (rEnv && isNewerEnvelope(rEnv, runtimeState)) {
                    if (rEnv.payload && rEnv.payload.lastFinishEventId) {
                        recordFinishId(rEnv.payload.lastFinishEventId);
                    }
                    runtimeState = rEnv;
                    if (diskLoaded) {
                        notifyRuntime(runtimeState, "");
                    }
                }
            }
        }
        if (tag === "read_runtime_init" && !dataReadBusy && !runtimeReadBusy && !diskLoaded) {
            diskLoaded = true;
            notifyDiskLoaded();
        }
        return;
    }

    if (tag === "poll_stat") {
        pollBusy = false;
        if (exitCode !== 0) return;
        var lines = String(stdoutText || "").trim().split("\n");
        var dSig = lines.length > 0 ? lines[0].trim() : "MISSING";
        var rSig = lines.length > 1 ? lines[1].trim() : "MISSING";

        if (!dataWriteBusy && dSig !== "MISSING" && dSig !== dataStatSig) {
            dataReadBusy = true;
            execOnHost("read_data", buildReadFileCmd(DATA_FILE));
        }
        if (!runtimeWriteBusy && rSig !== "MISSING" && rSig !== runtimeStatSig) {
            runtimeReadBusy = true;
            execOnHost("read_runtime", buildReadFileCmd(RUNTIME_FILE));
        }
        return;
    }

    if (tag === "write_data_chunk") {
        if (exitCode !== 0) {
            dataChunkQueue = [];
            dataWriteBusy = false;
            return;
        }
        runNextDataChunk();
        return;
    }

    if (tag === "write_data_final") {
        if (exitCode === 0) {
            var newDSig = String(stdoutText || "").trim();
            if (newDSig) dataStatSig = newDSig;
        }
        dataWriteBusy = false;
        if (dataWritePending) {
            flushDataWrite();
        }
        return;
    }

    if (tag === "write_runtime_chunk") {
        if (exitCode !== 0) {
            runtimeChunkQueue = [];
            runtimeWriteBusy = false;
            return;
        }
        runNextRuntimeChunk();
        return;
    }

    if (tag === "write_runtime_final") {
        if (exitCode === 0) {
            var newRSig = String(stdoutText || "").trim();
            if (newRSig) runtimeStatSig = newRSig;
        }
        runtimeWriteBusy = false;
        if (runtimeWritePending) {
            flushRuntimeWrite();
        }
        return;
    }
}

// ==================== UTF-8 BASE64 (NO DEPRECATED Qt.btoa) ====================

var B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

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
