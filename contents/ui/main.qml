import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

import "../code/I18n.js" as I18n
import "../code/TimerEngine.js" as Engine
import "../code/StreakStore.js" as Store
import "../code/SharedState.js" as SharedState

PlasmoidItem {
    id: root

    // Core reactive state
    property string currentMode: Plasmoid.configuration.defaultMode || "timer" // "timer" | "pomodoro" | "stopwatch"
    property bool running: false
    property bool paused: false
    property bool inBreakPhase: false
    property int pomodoroCycleCount: 1
    property string activePresetTag: ""

    // Multi-instance sync metadata (panel + desktop + plasmawindowed)
    readonly property string instanceId: SharedState.makeInstanceId()
    property string runSessionId: ""
    property string runOwnerId: ""
    property string lastFinishEventId: ""
    property bool sharedReady: false
    property bool applyingSharedData: false
    property bool applyingSharedRuntime: false
    property bool isSharedIoHost: false
    property var lastMirroredData: ({})
    property var pendingConfigDataPatch: ({})
    property var pendingCmdTags: ({})

    // Timestamp-based accurate timekeeping (immune to sleep / timer drift)
    property double startedAtMs: 0
    property double accumulatedMs: 0
    property int targetDurationSec: Plasmoid.configuration.lastTimerSeconds || 1500
    property int currentElapsedSec: 0

    // Break suggestion banner
    property bool breakSuggestionVisible: false
    property int suggestedBreakSec: 0
    property int lastSavedFocusSec: 0

    // Popup navigation & pin state
    property bool showHubView: false
    property int activeHubTab: 0
    property bool pinned: false
    property bool contextMenuOpen: false
    property Item compactVisualRef: null
    hideOnWindowDeactivate: !pinned && !contextMenuOpen

    // Parsed configuration & category helpers
    readonly property string lang: Plasmoid.configuration.language || "auto"
    readonly property var globalTimerPresets: Engine.parseTimerPresets(Plasmoid.configuration.timerPresetsJson)
    readonly property var globalPomodoroPresets: Engine.parsePomodoroPresets(Plasmoid.configuration.pomodoroPresetsJson)
    readonly property var categoriesList: Store.parseCategories(Plasmoid.configuration.categoriesJson)
    readonly property string timerCatId: Store.findCategory(categoriesList, Plasmoid.configuration.timerCategoryId)
        ? Plasmoid.configuration.timerCategoryId
        : ""
    readonly property string pomodoroCatId: Store.findCategory(categoriesList, Plasmoid.configuration.pomodoroCategoryId)
        ? Plasmoid.configuration.pomodoroCategoryId
        : ""
    readonly property string stopwatchCatId: Store.findCategory(categoriesList, Plasmoid.configuration.stopwatchCategoryId)
        ? Plasmoid.configuration.stopwatchCategoryId
        : ""

    readonly property string timerCatName: Store.getCategoryName(categoriesList, timerCatId, t("uncategorized"))
    readonly property string pomodoroCatName: Store.getCategoryName(categoriesList, pomodoroCatId, t("uncategorized"))
    readonly property string stopwatchCatName: Store.getCategoryName(categoriesList, stopwatchCatId, t("uncategorized"))

    readonly property string activeCatId: currentMode === "timer"
        ? timerCatId
        : (currentMode === "pomodoro" ? pomodoroCatId : stopwatchCatId)
    readonly property string activeCatName: Store.getCategoryName(categoriesList, activeCatId, t("uncategorized"))

    // Effective presets show ONLY the presets configured for that mode's selected category (or global presets when Unspecified)
    readonly property var timerPresets: Store.getEffectiveTimerPresets(categoriesList, timerCatId, globalTimerPresets)
    readonly property var pomodoroPresets: Store.getEffectivePomodoroPresets(categoriesList, pomodoroCatId, globalPomodoroPresets)

    readonly property var recordsObj: Store.parseRecords(Plasmoid.configuration.recordsJson)
    readonly property var historyArr: Store.parseHistory(Plasmoid.configuration.sessionsHistoryJson)

    readonly property var streakRulesCfg: ({
        timerStreakRule: Plasmoid.configuration.timerStreakRule,
        timerStreakMinMinutes: Plasmoid.configuration.timerStreakMinMinutes,
        timerStreakMinSessions: Plasmoid.configuration.timerStreakMinSessions,
        pomodoroStreakRule: Plasmoid.configuration.pomodoroStreakRule,
        pomodoroStreakMinCycles: Plasmoid.configuration.pomodoroStreakMinCycles,
        pomodoroStreakMinMinutes: Plasmoid.configuration.pomodoroStreakMinMinutes,
        stopwatchStreakRule: Plasmoid.configuration.stopwatchStreakRule,
        stopwatchStreakMinMinutes: Plasmoid.configuration.stopwatchStreakMinMinutes,
        stopwatchStreakExtendedMin: Plasmoid.configuration.stopwatchStreakExtendedMin
    })

    readonly property var savePolicyCfg: ({
        stopwatchSavePolicy: Plasmoid.configuration.stopwatchSavePolicy || "all",
        stopwatchMinSaveMinutes: Plasmoid.configuration.stopwatchMinSaveMinutes || 5,
        countdownSavePolicy: Plasmoid.configuration.countdownSavePolicy || "all",
        countdownMinSaveMinutes: Plasmoid.configuration.countdownMinSaveMinutes || 5
    })

    readonly property bool canPauseCurrent: {
        if (currentMode === "stopwatch" && !inBreakPhase) {
            return Plasmoid.configuration.stopwatchAllowPause;
        }
        return true;
    }

    // Active Stopwatch category record (if a category is selected) or global record (when Unspecified)
    readonly property int activeStopwatchRecordSec: {
        if (stopwatchCatId !== "") {
            return Store.getMaxSessionSec(historyArr, "stopwatch", stopwatchCatId, categoriesList);
        }
        var histMax = Store.getMaxSessionSec(historyArr, "stopwatch", "__all__", categoriesList);
        return Math.max(histMax, recordsObj.stopwatchMaxSec || 0);
    }

    readonly property var stopwatchMeta: Engine.computeStopwatchProgress(
        currentElapsedSec,
        Plasmoid.configuration.stopwatchProgressTarget || "record",
        activeStopwatchRecordSec,
        Plasmoid.configuration.stopwatchGoalMinutes || 30
    )

    readonly property bool isNewRecord: (currentMode === "stopwatch" && !inBreakPhase && stopwatchMeta.isNewRecord)

    readonly property bool stopwatchBreakEnabled: (Plasmoid.configuration.breakMode || "proportional") !== "none"
    readonly property int stopwatchMenuBreakSec: {
        var bm = Plasmoid.configuration.breakMode || "proportional";
        if (bm === "none") return 0;
        if (bm === "fixed") return Math.max(60, (Plasmoid.configuration.fixedBreakMinutes || 5) * 60);
        if (currentMode === "stopwatch" && !inBreakPhase && currentElapsedSec >= 10) {
            return Engine.computeBreakSeconds(currentElapsedSec, "proportional", Plasmoid.configuration.flowRatio || 5, 5);
        }
        if (suggestedBreakSec > 0) return suggestedBreakSec;
        return 0;
    }
    readonly property string stopwatchMenuBreakText: "      " + t(
        "ctxStopwatchBreak",
        stopwatchMenuBreakSec > 0 ? Engine.formatDuration(stopwatchMenuBreakSec, false) : "--:--"
    )

    readonly property int displaySeconds: {
        if (currentMode === "stopwatch" && !inBreakPhase) {
            return currentElapsedSec;
        }
        return Math.max(0, targetDurationSec - currentElapsedSec);
    }

    readonly property string displayTimeText: Engine.formatDuration(displaySeconds, false)

    readonly property real progressFraction: {
        if (currentMode === "stopwatch" && !inBreakPhase) {
            return stopwatchMeta.progress;
        }
        if (targetDurationSec <= 0) return 0.0;
        if (!running && !paused && currentElapsedSec === 0) return 0.0;
        return Math.max(0.0, Math.min(1.0, currentElapsedSec / targetDurationSec));
    }

    readonly property string statusBadgeText: {
        if (paused) return t("statePaused");
        if (inBreakPhase) return t("stateBreak");
        if (!running) return t("stateIdle");
        if (currentMode === "stopwatch") {
            return isNewRecord ? t("stateNewRecord") : t("stateStopwatch");
        }
        return t("stateFocus");
    }

    function t(key, a1, a2, a3) {
        return I18n.tr(key, lang, a1, a2, a3);
    }

    function selectModeCategory(mode, catId) {
        var next = catId || "";
        applyingSharedRuntime = true;
        if (mode === "timer") {
            Plasmoid.configuration.timerCategoryId = next;
        } else if (mode === "pomodoro") {
            Plasmoid.configuration.pomodoroCategoryId = next;
        } else {
            Plasmoid.configuration.stopwatchCategoryId = next;
        }
        Plasmoid.configuration.activeCategoryId = next;
        applyingSharedRuntime = false;
        saveRuntimeState();
    }

    function clearCategoryRefs(targetId) {
        if (!targetId) return;
        var changed = false;
        applyingSharedRuntime = true;
        if (Plasmoid.configuration.timerCategoryId === targetId) { Plasmoid.configuration.timerCategoryId = ""; changed = true; }
        if (Plasmoid.configuration.pomodoroCategoryId === targetId) { Plasmoid.configuration.pomodoroCategoryId = ""; changed = true; }
        if (Plasmoid.configuration.stopwatchCategoryId === targetId) { Plasmoid.configuration.stopwatchCategoryId = ""; changed = true; }
        if (Plasmoid.configuration.activeCategoryId === targetId) { Plasmoid.configuration.activeCategoryId = ""; changed = true; }
        applyingSharedRuntime = false;
        if (changed) {
            saveRuntimeState();
        }
    }

    function selectCategory(catId) {
        selectModeCategory(currentMode, catId);
    }

    function localDataSnapshot() {
        return {
            sessionsHistoryJson: Plasmoid.configuration.sessionsHistoryJson || "[]",
            recordsJson: Plasmoid.configuration.recordsJson || JSON.stringify(SharedState.EMPTY_RECORDS),
            categoriesJson: Plasmoid.configuration.categoriesJson || "[]",
            timerPresetsJson: Plasmoid.configuration.timerPresetsJson || "[900,1500,2700,3600]",
            pomodoroPresetsJson: Plasmoid.configuration.pomodoroPresetsJson || "[{\"focus\":25,\"brk\":5},{\"focus\":30,\"brk\":5},{\"focus\":50,\"brk\":10},{\"focus\":90,\"brk\":20}]"
        };
    }

    function mirrorDataLocally(dataObj) {
        if (!dataObj || typeof dataObj !== "object") return;
        applyingSharedData = true;
        for (var i = 0; i < SharedState.DATA_KEYS.length; i++) {
            var k = SharedState.DATA_KEYS[i];
            if (dataObj[k] !== undefined) {
                lastMirroredData[k] = dataObj[k];
                if (Plasmoid.configuration[k] !== dataObj[k]) {
                    Plasmoid.configuration[k] = dataObj[k];
                }
            }
        }
        applyingSharedData = false;
    }

    function commitSharedDataPatch(patch) {
        if (!patch || typeof patch !== "object") return;
        mirrorDataLocally(patch);
        if (Plasmoid.configuration.syncSharedHistory) {
            SharedState.publishDataPatch(instanceId, patch);
        }
    }

    function buildSharedRuntimePayload() {
        return {
            mode: currentMode,
            running: running,
            paused: paused,
            inBreakPhase: inBreakPhase,
            pomodoroCycleCount: pomodoroCycleCount,
            activePresetTag: activePresetTag,
            startedAtMs: startedAtMs,
            accumulatedMs: accumulatedMs,
            targetDurationSec: targetDurationSec,
            breakSuggestionVisible: breakSuggestionVisible,
            suggestedBreakSec: suggestedBreakSec,
            lastSavedFocusSec: lastSavedFocusSec,
            timerCategoryId: Plasmoid.configuration.timerCategoryId || "",
            pomodoroCategoryId: Plasmoid.configuration.pomodoroCategoryId || "",
            stopwatchCategoryId: Plasmoid.configuration.stopwatchCategoryId || "",
            activeCategoryId: Plasmoid.configuration.activeCategoryId || "",
            runSessionId: runSessionId,
            runOwnerId: runOwnerId,
            lastFinishEventId: lastFinishEventId
        };
    }

    function applySharedRuntimePayload(rt) {
        if (!rt || typeof rt !== "object" || !rt.mode) return;
        applyingSharedRuntime = true;
        if (rt.lastFinishEventId) {
            lastFinishEventId = rt.lastFinishEventId;
            SharedState.recordFinishId(rt.lastFinishEventId);
        }
        currentMode = rt.mode;
        inBreakPhase = !!rt.inBreakPhase;
        pomodoroCycleCount = rt.pomodoroCycleCount || 1;
        activePresetTag = rt.activePresetTag || "";
        targetDurationSec = (rt.targetDurationSec !== undefined) ? rt.targetDurationSec : targetDurationSec;
        accumulatedMs = Number(rt.accumulatedMs) || 0;
        startedAtMs = Number(rt.startedAtMs) || 0;
        paused = !!rt.paused;
        running = !!rt.running;
        if (rt.breakSuggestionVisible !== undefined) breakSuggestionVisible = !!rt.breakSuggestionVisible;
        if (rt.suggestedBreakSec !== undefined) suggestedBreakSec = parseInt(rt.suggestedBreakSec, 10) || 0;
        if (rt.lastSavedFocusSec !== undefined) lastSavedFocusSec = parseInt(rt.lastSavedFocusSec, 10) || 0;
        if (rt.runSessionId !== undefined) runSessionId = String(rt.runSessionId || "");
        if (rt.runOwnerId !== undefined) runOwnerId = String(rt.runOwnerId || "");

        for (var i = 0; i < SharedState.RUNTIME_CAT_KEYS.length; i++) {
            var ck = SharedState.RUNTIME_CAT_KEYS[i];
            if (rt[ck] !== undefined && Plasmoid.configuration[ck] !== rt[ck]) {
                Plasmoid.configuration[ck] = rt[ck];
            }
        }
        applyingSharedRuntime = false;
        saveLocalRuntimeState();
        syncElapsed();
    }

    function ensureNewRunSession() {
        runSessionId = instanceId + "_" + Date.now() + "_" + Math.floor(Math.random() * 10000);
        runOwnerId = instanceId;
    }

    function queueConfigDataSync(key, value) {
        if (!sharedReady || applyingSharedData || !Plasmoid.configuration.syncSharedHistory) return;
        if (lastMirroredData[key] === value) return;
        lastMirroredData[key] = value;
        pendingConfigDataPatch[key] = value;
        configDataFlushTimer.restart();
    }

    function registerSharedSync() {
        if (!(Plasmoid.configuration.syncSharedHistory || Plasmoid.configuration.syncLiveTimer)) {
            sharedReady = true;
            return;
        }
        SharedState.subscribe(instanceId, {
            exec: function(tag, cmd) {
                if (!pendingCmdTags[cmd]) pendingCmdTags[cmd] = [];
                pendingCmdTags[cmd].push(tag);
                sharedSyncExec.connectSource(cmd);
            },
            onHostChanged: function(active) {
                root.isSharedIoHost = active;
            },
            onData: function(env) {
                if (!Plasmoid.configuration.syncSharedHistory || !env || !env.payload) return;
                root.mirrorDataLocally(env.payload);
            },
            onRuntime: function(env) {
                if (!Plasmoid.configuration.syncLiveTimer || !env || !env.payload) return;
                root.applySharedRuntimePayload(env.payload);
            },
            onDiskLoaded: function(sharedDataEnv, sharedRuntimeEnv) {
                root.handleSharedDiskLoaded(sharedDataEnv, sharedRuntimeEnv);
            }
        });
    }

    function handleSharedDataLoaded(sharedDataEnv) {
        if (!Plasmoid.configuration.syncSharedHistory) return;
        var localSnap = localDataSnapshot();
        var hasLocal = SharedState.hasMeaningfulLocalData(localSnap);
        if (!Plasmoid.configuration.migratedToSharedV1) {
            if (hasLocal) {
                if (!sharedDataEnv) {
                    mirrorDataLocally(localSnap);
                    SharedState.publishDataPatch(instanceId, localSnap);
                } else {
                    var merged = SharedState.mergeLocalIntoSharedData(sharedDataEnv.payload, localSnap);
                    mirrorDataLocally(merged.data);
                    if (merged.changed) {
                        SharedState.publishDataPatch(instanceId, merged.data);
                    }
                }
            } else if (sharedDataEnv && sharedDataEnv.payload) {
                mirrorDataLocally(sharedDataEnv.payload);
            } else {
                mirrorDataLocally(localSnap);
            }
            Plasmoid.configuration.migratedToSharedV1 = true;
        } else {
            if (sharedDataEnv && sharedDataEnv.payload) {
                mirrorDataLocally(sharedDataEnv.payload);
            } else if (hasLocal) {
                // Safety net: restore disk file if externally removed while local mirror still has data
                mirrorDataLocally(localSnap);
                SharedState.publishDataPatch(instanceId, localSnap);
            } else {
                mirrorDataLocally(localSnap);
            }
        }
    }

    function handleSharedRuntimeLoaded(sharedRuntimeEnv) {
        if (!Plasmoid.configuration.syncLiveTimer) return;
        if (sharedRuntimeEnv && sharedRuntimeEnv.payload) {
            applySharedRuntimePayload(sharedRuntimeEnv.payload);
        } else if (running || paused || currentElapsedSec > 0
            || (Plasmoid.configuration.timerCategoryId || "") !== ""
            || (Plasmoid.configuration.pomodoroCategoryId || "") !== ""
            || (Plasmoid.configuration.stopwatchCategoryId || "") !== "") {
            if (!runOwnerId) runOwnerId = instanceId;
            if (!runSessionId) ensureNewRunSession();
            SharedState.publishRuntime(instanceId, buildSharedRuntimePayload());
        }
    }

    function handleSharedDiskLoaded(sharedDataEnv, sharedRuntimeEnv) {
        handleSharedDataLoaded(sharedDataEnv);
        handleSharedRuntimeLoaded(sharedRuntimeEnv);
        sharedReady = true;
    }

    function jumpToCategoryHistory(catId, modeFilter) {
        Plasmoid.configuration.lastHistoryCategory = (catId === undefined || catId === null) ? "" : String(catId);
        if (modeFilter) {
            Plasmoid.configuration.lastHistoryFilter = modeFilter;
        }
        Plasmoid.configuration.lastHubTabId = "history";
        showHubView = true;
    }

    Plasmoid.title: t("appTitle")
    Plasmoid.icon: "chronometer"
    Plasmoid.status: (running || paused || breakSuggestionVisible)
        ? PlasmaCore.Types.ActiveStatus
        : PlasmaCore.Types.PassiveStatus
    Plasmoid.backgroundHints: PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground

    toolTipMainText: displayTimeText + " — " + statusBadgeText
    toolTipSubText: {
        var catKey = activeCatId !== "" ? activeCatId : "__all__";
        var modeStats = Store.computeModeStats(historyArr, recordsObj, currentMode, streakRulesCfg, catKey, categoriesList);
        var modeLabel = currentMode === "timer" ? t("modeTimer")
            : (currentMode === "pomodoro" ? t("modePomodoro") : t("modeStopwatch"));
        var catSuffix = activeCatId !== "" ? (" · " + activeCatName) : "";
        var maxStr = modeStats.maxSessionSec > 0
            ? Engine.formatDuration(modeStats.maxSessionSec, false)
            : t("noneYet");
        return modeLabel + catSuffix
            + " • " + t("currentStreak") + ": " + t("daysUnit", modeStats.currentStreak)
            + " • " + t("maxLabel", maxStr);
    }

    readonly property bool inPanel: (
        Plasmoid.formFactor === PlasmaCore.Types.Horizontal
        || Plasmoid.formFactor === PlasmaCore.Types.Vertical
        || Plasmoid.location === PlasmaCore.Types.TopEdge
        || Plasmoid.location === PlasmaCore.Types.BottomEdge
        || Plasmoid.location === PlasmaCore.Types.LeftEdge
        || Plasmoid.location === PlasmaCore.Types.RightEdge
    )

    // Always use CompactRepresentation inside panels (so FullRepresentation opens as a floating popup window)
    // and FullRepresentation on desktop / plasmawindowed (never collapsing when shrunk ultra-small)
    preferredRepresentation: inPanel ? compactRepresentation : fullRepresentation

    NotificationHelper {
        id: notifier
    }

    SoundHelper {
        id: soundPlayer
    }

    // Reusable native QMenu submenu attached directly to a PlasmaCore.Action (exact row-height cascade like KDE Digital Clock)
    component NativeCategorySubmenu: Item {
        id: subBind
        required property string targetMode
        required property string selectedCatId
        required property PlasmaCore.Action hostAction
        visible: false

        PlasmaExtras.Menu {
            id: nativeMenu
            visualParent: subBind.hostAction

            PlasmaExtras.MenuItem {
                text: root.t("uncategorized")
                checkable: true
                checked: subBind.selectedCatId === ""
                onClicked: root.selectModeCategory(subBind.targetMode, "")
            }

            PlasmaExtras.MenuItem {
                separator: true
                visible: root.categoriesList.length > 0
            }
        }

        Instantiator {
            model: root.categoriesList
            delegate: PlasmaExtras.MenuItem {
                required property var modelData
                text: modelData.name
                checkable: true
                checked: subBind.selectedCatId === modelData.id
                onClicked: root.selectModeCategory(subBind.targetMode, modelData.id)
            }
            onObjectAdded: function(index, object) {
                nativeMenu.addMenuItem(object);
            }
            onObjectRemoved: function(index, object) {
                nativeMenu.removeMenuItem(object);
            }
        }
    }

    NativeCategorySubmenu {
        targetMode: "stopwatch"
        selectedCatId: root.stopwatchCatId
        hostAction: panelSwCatAction
    }

    NativeCategorySubmenu {
        targetMode: "timer"
        selectedCatId: root.timerCatId
        hostAction: panelTimerCatAction
    }

    NativeCategorySubmenu {
        targetMode: "pomodoro"
        selectedCatId: root.pomodoroCatId
        hostAction: panelPomoCatAction
    }

    P5Support.DataSource {
        id: launcherExec
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName) {
            disconnectSource(sourceName);
        }
    }

    function syncDesktopLauncher(enabled) {
        var desktopFile = "$HOME/.local/share/applications/io.github.agustin-arg.focustimerstreaks.desktop";
        if (enabled) {
            var cmd = "mkdir -p \"$HOME/.local/share/applications\" && cat << 'EOF' > \"" + desktopFile + "\"\n"
                + "[Desktop Entry]\n"
                + "Type=Application\n"
                + "Name=Focus Timer & Streaks\n"
                + "Comment=Countdown timer, Pomodoro cycles, and stopwatch with streaks\n"
                + "Comment[es]=Temporizador, Pomodoro y cronómetro con rachas\n"
                + "Exec=plasmawindowed io.github.agustin-arg.focustimerstreaks\n"
                + "Icon=chronometer\n"
                + "Categories=Utility;Clock;KDE;\n"
                + "EOF\n"
                + "(command -v kbuildsycoca6 >/dev/null 2>&1 && kbuildsycoca6 --noincremental >/dev/null 2>&1 || true)";
            launcherExec.connectSource(cmd);
        } else {
            var rmCmd = "rm -f \"" + desktopFile + "\" && (command -v kbuildsycoca6 >/dev/null 2>&1 && kbuildsycoca6 --noincremental >/dev/null 2>&1 || true)";
            launcherExec.connectSource(rmCmd);
        }
    }

    P5Support.DataSource {
        id: sharedSyncExec
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            var exitCode = data["exit code"];
            var stdoutText = data["stdout"] || "";
            disconnectSource(sourceName);
            var queue = root.pendingCmdTags[sourceName];
            var tag = (queue && queue.length > 0) ? queue.shift() : "";
            if (queue && queue.length === 0) {
                delete root.pendingCmdTags[sourceName];
            }
            if (tag) {
                SharedState.handleExecResult(tag, exitCode, stdoutText);
            }
        }
    }

    // Single elected host per process polls file stat every 1 s for cross-process sync (plasmashell <-> plasmawindowed)
    Timer {
        id: sharedPollTimer
        interval: 1000
        repeat: true
        running: root.isSharedIoHost && root.sharedReady && (Plasmoid.configuration.syncSharedHistory || Plasmoid.configuration.syncLiveTimer)
        onTriggered: SharedState.requestPoll(root.instanceId)
    }

    // Coalesce multi-key Settings Apply updates (e.g. Backup Import / Demo / Clear History) into a single atomic revision
    Timer {
        id: configDataFlushTimer
        interval: 60
        repeat: false
        onTriggered: {
            var patch = root.pendingConfigDataPatch;
            root.pendingConfigDataPatch = ({});
            if (Object.keys(patch).length > 0 && Plasmoid.configuration.syncSharedHistory) {
                SharedState.publishDataPatch(root.instanceId, patch);
            }
        }
    }

    Connections {
        target: Plasmoid.configuration
        function onRegisterAppLauncherChanged() {
            root.syncDesktopLauncher(Plasmoid.configuration.registerAppLauncher);
        }
        function onSessionsHistoryJsonChanged() {
            root.queueConfigDataSync("sessionsHistoryJson", Plasmoid.configuration.sessionsHistoryJson);
        }
        function onRecordsJsonChanged() {
            root.queueConfigDataSync("recordsJson", Plasmoid.configuration.recordsJson);
        }
        function onCategoriesJsonChanged() {
            root.queueConfigDataSync("categoriesJson", Plasmoid.configuration.categoriesJson);
        }
        function onTimerPresetsJsonChanged() {
            root.queueConfigDataSync("timerPresetsJson", Plasmoid.configuration.timerPresetsJson);
        }
        function onPomodoroPresetsJsonChanged() {
            root.queueConfigDataSync("pomodoroPresetsJson", Plasmoid.configuration.pomodoroPresetsJson);
        }
        function onSyncSharedHistoryChanged() {
            if (Plasmoid.configuration.syncSharedHistory || Plasmoid.configuration.syncLiveTimer) {
                root.registerSharedSync();
                if (Plasmoid.configuration.syncSharedHistory && SharedState.isDiskLoaded()) {
                    root.handleSharedDataLoaded(SharedState.getDataState());
                }
            } else {
                SharedState.unsubscribe(root.instanceId);
                root.isSharedIoHost = false;
            }
        }
        function onSyncLiveTimerChanged() {
            if (Plasmoid.configuration.syncSharedHistory || Plasmoid.configuration.syncLiveTimer) {
                root.registerSharedSync();
                if (Plasmoid.configuration.syncLiveTimer && SharedState.isDiskLoaded()) {
                    root.handleSharedRuntimeLoaded(SharedState.getRuntimeState());
                }
            } else {
                SharedState.unsubscribe(root.instanceId);
                root.isSharedIoHost = false;
            }
        }
    }

    Timer {
        id: tickTimer
        interval: 250
        repeat: true
        running: root.running
        onTriggered: root.syncElapsed()
    }

    Component.onCompleted: {
        lastMirroredData = localDataSnapshot();
        restoreRuntimeState();
        registerSharedSync();
    }

    Component.onDestruction: {
        SharedState.unsubscribe(instanceId);
    }

    function saveLocalRuntimeState() {
        var payload = {
            mode: currentMode,
            running: running,
            paused: paused,
            inBreakPhase: inBreakPhase,
            pomodoroCycleCount: pomodoroCycleCount,
            activePresetTag: activePresetTag,
            startedAtMs: startedAtMs,
            accumulatedMs: accumulatedMs,
            targetDurationSec: targetDurationSec,
            showHubView: showHubView,
            activeHubTab: activeHubTab
        };
        Plasmoid.configuration.runtimeStateJson = JSON.stringify(payload);
    }

    function saveRuntimeState() {
        saveLocalRuntimeState();
        if (sharedReady && !applyingSharedRuntime && Plasmoid.configuration.syncLiveTimer) {
            SharedState.publishRuntime(instanceId, buildSharedRuntimePayload());
        }
    }

    function restoreRuntimeState() {
        var raw = Plasmoid.configuration.runtimeStateJson;
        if (!raw) {
            resetToModeDefaults(currentMode);
            return;
        }
        try {
            var st = JSON.parse(raw);
            if (!st || !st.mode) {
                resetToModeDefaults(currentMode);
                return;
            }
            currentMode = st.mode;
            inBreakPhase = !!st.inBreakPhase;
            pomodoroCycleCount = st.pomodoroCycleCount || 1;
            activePresetTag = st.activePresetTag || "";
            targetDurationSec = st.targetDurationSec || (Plasmoid.configuration.lastTimerSeconds || 1500);
            accumulatedMs = st.accumulatedMs || 0;
            startedAtMs = st.startedAtMs || 0;
            paused = !!st.paused;
            running = !!st.running;
            if (st.showHubView !== undefined) showHubView = !!st.showHubView;
            if (st.activeHubTab !== undefined) activeHubTab = st.activeHubTab;
            syncElapsed();
        } catch (e) {
            resetToModeDefaults(currentMode);
        }
    }

    function syncElapsed() {
        var totalMs = accumulatedMs;
        if (running && startedAtMs > 0) {
            totalMs += Math.max(0, Date.now() - startedAtMs);
        }
        var sec = Math.floor(totalMs / 1000);
        currentElapsedSec = sec;

        if (running && (currentMode !== "stopwatch" || inBreakPhase) && targetDurationSec > 0) {
            var isOwner = !Plasmoid.configuration.syncLiveTimer || (runOwnerId === "" || runOwnerId === instanceId);
            // Non-owner instances wait 2.2 s past 00:00 so the owner handles finish first (failover if owner closed)
            var thresholdMs = isOwner ? (targetDurationSec * 1000) : (targetDurationSec * 1000 + 2200);
            if (totalMs >= thresholdMs) {
                var baseRun = runSessionId || (currentMode + "_" + startedAtMs);
                var evId = "fin_" + baseRun + "_" + (inBreakPhase ? "brk" : "foc") + "_" + targetDurationSec;
                if (SharedState.claimFinishEvent(evId)) {
                    handleCountdownFinished(evId);
                }
            }
        }
    }

    function resetToModeDefaults(mode) {
        running = false;
        paused = false;
        inBreakPhase = false;
        startedAtMs = 0;
        accumulatedMs = 0;
        currentElapsedSec = 0;
        runSessionId = "";
        runOwnerId = "";
        currentMode = mode;

        if (mode === "timer") {
            targetDurationSec = Plasmoid.configuration.lastTimerSeconds || 1500;
            activePresetTag = Engine.formatDuration(targetDurationSec, false);
        } else if (mode === "pomodoro") {
            var fm = Plasmoid.configuration.lastPomodoroFocusMinutes || 30;
            var bm = Plasmoid.configuration.lastPomodoroBreakMinutes || 5;
            targetDurationSec = fm * 60;
            activePresetTag = Engine.formatPomodoroPreset(fm, bm);
        } else {
            targetDurationSec = 0;
            activePresetTag = "";
        }
        saveRuntimeState();
    }

    function adjustIdleTimerSeconds(deltaSec) {
        if (running || paused || currentMode !== "timer") return;
        var nextSec = Math.max(60, Math.min(3600 * 6, targetDurationSec + deltaSec));
        targetDurationSec = nextSec;
        activePresetTag = Engine.formatDuration(nextSec, false);
        Plasmoid.configuration.lastTimerSeconds = nextSec;
        saveRuntimeState();
    }

    function startTimerPreset(seconds) {
        breakSuggestionVisible = false;
        currentMode = "timer";
        inBreakPhase = false;
        paused = false;
        targetDurationSec = Math.max(30, seconds);
        activePresetTag = Engine.formatDuration(targetDurationSec, false);
        Plasmoid.configuration.lastTimerSeconds = targetDurationSec;
        Plasmoid.configuration.defaultMode = "timer";
        accumulatedMs = 0;
        currentElapsedSec = 0;
        startedAtMs = Date.now();
        ensureNewRunSession();
        running = true;
        saveRuntimeState();
    }

    function startPomodoroPreset(focusMinutes, breakMinutes) {
        breakSuggestionVisible = false;
        currentMode = "pomodoro";
        inBreakPhase = false;
        paused = false;
        pomodoroCycleCount = 1;
        activePresetTag = Engine.formatPomodoroPreset(focusMinutes, breakMinutes);
        Plasmoid.configuration.lastPomodoroFocusMinutes = focusMinutes;
        Plasmoid.configuration.lastPomodoroBreakMinutes = breakMinutes;
        Plasmoid.configuration.defaultMode = "pomodoro";
        targetDurationSec = Math.max(60, focusMinutes * 60);
        accumulatedMs = 0;
        currentElapsedSec = 0;
        startedAtMs = Date.now();
        ensureNewRunSession();
        running = true;
        saveRuntimeState();
    }

    function startStopwatch() {
        breakSuggestionVisible = false;
        currentMode = "stopwatch";
        inBreakPhase = false;
        paused = false;
        activePresetTag = "";
        Plasmoid.configuration.defaultMode = "stopwatch";
        targetDurationSec = 0;
        accumulatedMs = 0;
        currentElapsedSec = 0;
        startedAtMs = Date.now();
        ensureNewRunSession();
        running = true;
        saveRuntimeState();
    }

    function startOrResume() {
        breakSuggestionVisible = false;
        if (running) return;
        if (!paused && currentElapsedSec === 0) {
            if (currentMode === "timer" && targetDurationSec <= 0) {
                targetDurationSec = Plasmoid.configuration.lastTimerSeconds || 1500;
            } else if (currentMode === "pomodoro" && targetDurationSec <= 0) {
                targetDurationSec = (Plasmoid.configuration.lastPomodoroFocusMinutes || 30) * 60;
            }
        }
        paused = false;
        startedAtMs = Date.now();
        if (!runSessionId) {
            ensureNewRunSession();
        } else {
            runOwnerId = instanceId;
        }
        running = true;
        saveRuntimeState();
    }

    function pauseSession() {
        if (!running || !canPauseCurrent) return;
        syncElapsed();
        accumulatedMs += Math.max(0, Date.now() - startedAtMs);
        startedAtMs = 0;
        running = false;
        paused = true;
        saveRuntimeState();
    }

    function togglePlayPauseOrStop() {
        if (running) {
            if (canPauseCurrent) {
                pauseSession();
            } else {
                stopAndSaveSession();
            }
        } else {
            startOrResume();
        }
    }

    function recordFocusDuration(mode, durationSec, isCompletedCountdown) {
        var allowed = Store.shouldSaveSession(
            historyArr,
            categoriesList,
            mode,
            durationSec,
            activeCatId,
            !!isCompletedCountdown,
            savePolicyCfg
        );
        if (!allowed) {
            return {
                saved: false,
                beatGlobalRecord: false,
                beatCategoryRecord: false,
                beatBestStreak: false,
                newStreakValue: 0
            };
        }

        var res = Store.appendSession(
            Plasmoid.configuration.sessionsHistoryJson,
            Plasmoid.configuration.recordsJson,
            mode,
            durationSec,
            streakRulesCfg,
            activeCatId,
            activePresetTag,
            categoriesList
        );
        commitSharedDataPatch({
            sessionsHistoryJson: res.historyJson,
            recordsJson: res.recordsJson
        });
        return res;
    }

    function buildAchievementNotice(res, durationSec) {
        if (!res || !res.saved) return "";
        var msgs = [];
        var durFmt = Engine.formatDuration(durationSec, false);
        if (res.beatGlobalRecord && Plasmoid.configuration.notifyGlobalRecord) {
            msgs.push(t("globalRecordToast", durFmt));
        } else if (res.beatCategoryRecord && Plasmoid.configuration.notifyCategoryRecord) {
            msgs.push(t("catRecordToast", activeCatName, durFmt));
        }
        if (res.beatBestStreak && Plasmoid.configuration.notifyStreakBroken) {
            msgs.push(t("streakBrokenToast", activeCatName, res.newStreakValue));
        }
        return msgs.join(" • ");
    }

    function triggerFinishFeedback(message, btn1Text, btn1Cb, btn2Text, btn2Cb, forceNotify) {
        if (Plasmoid.configuration.playSoundOnFinish) {
            soundPlayer.playSound(Plasmoid.configuration.soundPath);
        }
        if ((Plasmoid.configuration.sendNotifications || forceNotify) && message) {
            notifier.send(t("appTitle"), message, btn1Text, btn1Cb, btn2Text, btn2Cb);
        }
    }

    function beginEarnedBreak(breakSec) {
        if (breakSec <= 0) return;
        breakSuggestionVisible = false;
        inBreakPhase = true;
        paused = false;
        targetDurationSec = breakSec;
        accumulatedMs = 0;
        currentElapsedSec = 0;
        startedAtMs = Date.now();
        ensureNewRunSession();
        running = true;
        saveRuntimeState();
    }

    function dismissBreak() {
        breakSuggestionVisible = false;
        suggestedBreakSec = 0;
        if (inBreakPhase) {
            inBreakPhase = false;
            running = false;
            paused = false;
            startedAtMs = 0;
            accumulatedMs = 0;
            currentElapsedSec = 0;
            if (currentMode === "pomodoro") {
                targetDurationSec = (Plasmoid.configuration.lastPomodoroFocusMinutes || 30) * 60;
            } else if (currentMode === "timer") {
                targetDurationSec = Plasmoid.configuration.lastTimerSeconds || 1500;
            } else {
                targetDurationSec = 0;
            }
            saveRuntimeState();
        }
    }

    function stopAndSaveSession() {
        syncElapsed();
        var elapsed = currentElapsedSec;
        var wasBreak = inBreakPhase;
        var mode = currentMode;

        running = false;
        paused = false;
        startedAtMs = 0;
        accumulatedMs = 0;
        currentElapsedSec = 0;

        if (wasBreak) {
            dismissBreak();
            return;
        }

        if (elapsed >= 10) {
            var res = recordFocusDuration(mode, elapsed, false);
            if (res.saved) {
                lastSavedFocusSec = elapsed;
            }

            var earnedBreak = Engine.computeBreakSeconds(
                elapsed,
                Plasmoid.configuration.breakMode || "proportional",
                Plasmoid.configuration.flowRatio || 5,
                Plasmoid.configuration.fixedBreakMinutes || 5
            );

            if (earnedBreak > 0 && res.saved) {
                if (Plasmoid.configuration.autoStartBreak) {
                    beginEarnedBreak(earnedBreak);
                    var achAuto = buildAchievementNotice(res, elapsed);
                    if (achAuto) {
                        notifier.send(t("appTitle"), achAuto, "", null, "", null);
                    }
                    return;
                } else {
                    suggestedBreakSec = earnedBreak;
                    breakSuggestionVisible = true;
                }
            }

            var achText = buildAchievementNotice(res, elapsed);
            if (achText) {
                notifier.send(
                    t("appTitle"),
                    achText,
                    (earnedBreak > 0 && res.saved) ? t("startBreakNow", Engine.formatDuration(earnedBreak, false)) : "",
                    (earnedBreak > 0 && res.saved) ? function() { root.beginEarnedBreak(earnedBreak); } : null,
                    (earnedBreak > 0 && res.saved) ? t("dismiss") : "",
                    (earnedBreak > 0 && res.saved) ? function() { root.dismissBreak(); } : null
                );
            }
        }

        resetToModeDefaults(mode);
    }

    function triggerStopwatchMenuBreak() {
        var brkSec = stopwatchMenuBreakSec;
        if (brkSec <= 0) return;
        if (currentMode === "stopwatch" && !inBreakPhase && currentElapsedSec >= 10) {
            syncElapsed();
            var elapsed = currentElapsedSec;
            running = false;
            paused = false;
            startedAtMs = 0;
            accumulatedMs = 0;
            currentElapsedSec = 0;
            var res = recordFocusDuration("stopwatch", elapsed, false);
            if (res.saved) lastSavedFocusSec = elapsed;
            beginEarnedBreak(brkSec);
            var ach = buildAchievementNotice(res, elapsed);
            if (ach) notifier.send(t("appTitle"), ach, "", null, "", null);
            return;
        }
        currentMode = "stopwatch";
        beginEarnedBreak(brkSec);
    }

    function resetSessionWithoutSaving() {
        breakSuggestionVisible = false;
        resetToModeDefaults(currentMode);
    }

    function handleCountdownFinished(finishEventId) {
        if (finishEventId) {
            lastFinishEventId = finishEventId;
        }
        running = false;
        paused = false;
        startedAtMs = 0;
        accumulatedMs = 0;
        runSessionId = "";
        runOwnerId = "";
        var completedSec = targetDurationSec;
        currentElapsedSec = 0;

        if (inBreakPhase) {
            inBreakPhase = false;
            if (currentMode === "pomodoro") {
                pomodoroCycleCount += 1;
                targetDurationSec = (Plasmoid.configuration.lastPomodoroFocusMinutes || 30) * 60;
                saveRuntimeState();
                triggerFinishFeedback(
                    t("pomodoroBreakDone", pomodoroCycleCount),
                    t("start"),
                    function() { root.startOrResume(); }
                );
            } else {
                resetToModeDefaults(currentMode);
                triggerFinishFeedback(t("pomodoroBreakDone", 1));
            }
            return;
        }

        var res = recordFocusDuration(currentMode, completedSec, true);
        if (res.saved) lastSavedFocusSec = completedSec;
        var achMsg = buildAchievementNotice(res, completedSec);

        if (currentMode === "pomodoro") {
            var cyclesBeforeLong = Math.max(2, Plasmoid.configuration.pomodoroCyclesBeforeLong || 4);
            var isLong = (pomodoroCycleCount % cyclesBeforeLong) === 0;
            var brkMin = isLong
                ? (Plasmoid.configuration.pomodoroLongBreakMinutes || 15)
                : (Plasmoid.configuration.lastPomodoroBreakMinutes || 5);
            var brkSec = Math.max(60, brkMin * 60);

            if (Plasmoid.configuration.autoStartBreak) {
                beginEarnedBreak(brkSec);
            } else {
                suggestedBreakSec = brkSec;
                breakSuggestionVisible = true;
                targetDurationSec = (Plasmoid.configuration.lastPomodoroFocusMinutes || 30) * 60;
                saveRuntimeState();
            }
            var pomoSummary = t("pomodoroFocusDone", Engine.formatDuration(brkSec, false));
            if (achMsg) pomoSummary += "\n" + achMsg;
            triggerFinishFeedback(
                pomoSummary,
                t("startBreakNow", Engine.formatDuration(brkSec, false)),
                function() { root.beginEarnedBreak(brkSec); },
                t("dismiss"),
                function() { root.dismissBreak(); },
                achMsg.length > 0
            );
        } else {
            var timerBrkSec = Engine.computeBreakSeconds(
                completedSec,
                Plasmoid.configuration.breakMode || "proportional",
                Plasmoid.configuration.flowRatio || 5,
                Plasmoid.configuration.fixedBreakMinutes || 5
            );
            if (timerBrkSec > 0) {
                if (Plasmoid.configuration.autoStartBreak) {
                    beginEarnedBreak(timerBrkSec);
                } else {
                    suggestedBreakSec = timerBrkSec;
                    breakSuggestionVisible = true;
                    saveRuntimeState();
                }
            } else {
                resetToModeDefaults("timer");
            }
            var timerSummary = t("timerFinishedMsg", Engine.formatDuration(completedSec, false));
            if (achMsg) timerSummary += "\n" + achMsg;
            triggerFinishFeedback(
                timerSummary,
                timerBrkSec > 0 ? t("startBreakNow", Engine.formatDuration(timerBrkSec, false)) : "",
                timerBrkSec > 0 ? function() { root.beginEarnedBreak(timerBrkSec); } : null,
                timerBrkSec > 0 ? t("dismiss") : "",
                timerBrkSec > 0 ? function() { root.dismissBreak(); } : null,
                achMsg.length > 0
            );
        }
    }

    function handlePanelIconClick() {
        if ((Plasmoid.configuration.iconClickAction || "toggle") === "popup") {
            root.expanded = !root.expanded;
        } else {
            togglePlayPauseOrStop();
        }
    }

    function handlePanelTextClick() {
        if ((Plasmoid.configuration.textClickAction || "popup") === "toggle") {
            togglePlayPauseOrStop();
        } else {
            root.expanded = !root.expanded;
        }
    }

    function timerPresetText(idx) {
        if (idx >= timerPresets.length) return "";
        return "⏱  " + Engine.formatDuration(timerPresets[idx], false);
    }

    function pomodoroPresetText(idx) {
        if (idx >= pomodoroPresets.length) return "";
        var p = pomodoroPresets[idx];
        return "🍅  " + Engine.formatPomodoroPreset(p.focus, p.brk);
    }

    readonly property bool ctxShowSession: Plasmoid.configuration.ctxShowSessionControls !== false
    readonly property bool ctxShowSw: Plasmoid.configuration.ctxShowStopwatch !== false
    readonly property bool ctxShowTm: Plasmoid.configuration.ctxShowTimer !== false
    readonly property bool ctxShowPm: Plasmoid.configuration.ctxShowPomodoro !== false
    readonly property bool ctxShowCat: Plasmoid.configuration.ctxShowCategories !== false

    // Right-click menu on the panel bar element
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: root.running
                ? (root.canPauseCurrent ? root.t("pause") : root.t("stopAndSave"))
                : (root.paused ? root.t("resume") : root.t("start"))
            icon.name: root.running
                ? (root.canPauseCurrent ? "media-playback-pause" : "media-playback-stop")
                : "media-playback-start"
            visible: root.ctxShowSession
            onTriggered: root.togglePlayPauseOrStop()
        },
        PlasmaCore.Action {
            text: root.inBreakPhase ? root.t("skipBreak") : root.t("stopAndSave")
            icon.name: root.inBreakPhase ? "media-skip-forward" : "document-save"
            visible: root.ctxShowSession && (root.running || root.paused) && (root.canPauseCurrent || root.inBreakPhase)
            onTriggered: root.inBreakPhase ? root.dismissBreak() : root.stopAndSaveSession()
        },
        PlasmaCore.Action {
            text: root.t("reset")
            icon.name: "edit-reset"
            visible: root.ctxShowSession && (root.running || root.paused || root.currentElapsedSec > 0)
            onTriggered: root.resetSessionWithoutSaving()
        },
        PlasmaCore.Action {
            isSeparator: true
            visible: root.ctxShowSession && (root.ctxShowSw || root.ctxShowTm || root.ctxShowPm)
        },
        // Stopwatch + indented Break + native Stopwatch Category submenu
        PlasmaCore.Action {
            text: root.t("ctxStartStopwatch")
            icon.name: "chronometer"
            visible: root.ctxShowSw
            onTriggered: root.startStopwatch()
        },
        PlasmaCore.Action {
            text: root.stopwatchMenuBreakText
            visible: root.ctxShowSw && root.stopwatchBreakEnabled
            enabled: root.stopwatchMenuBreakSec > 0
            onTriggered: root.triggerStopwatchMenuBreak()
        },
        PlasmaCore.Action {
            id: panelSwCatAction
            text: "      " + root.t("categoryMenu", root.stopwatchCatName)
            visible: root.ctxShowSw && root.ctxShowCat
        },
        PlasmaCore.Action {
            isSeparator: true
            visible: root.ctxShowSw && (root.ctxShowTm || root.ctxShowPm)
        },
        // Timer Category native submenu + Timer presets configured ONLY for that category (up to 12 slots)
        PlasmaCore.Action {
            id: panelTimerCatAction
            text: root.t("modeTimer") + " — " + root.t("categoryMenu", root.timerCatName)
            icon.name: "tag"
            visible: root.ctxShowTm && root.ctxShowCat
        },
        PlasmaCore.Action {
            text: "      " + root.t("noCategoryPresets")
            visible: root.ctxShowTm && root.timerPresets.length === 0
            enabled: false
        },
        PlasmaCore.Action {
            text: root.timerPresetText(0)
            visible: root.ctxShowTm && root.timerPresets.length > 0
            onTriggered: root.startTimerPreset(root.timerPresets[0])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(1)
            visible: root.ctxShowTm && root.timerPresets.length > 1
            onTriggered: root.startTimerPreset(root.timerPresets[1])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(2)
            visible: root.ctxShowTm && root.timerPresets.length > 2
            onTriggered: root.startTimerPreset(root.timerPresets[2])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(3)
            visible: root.ctxShowTm && root.timerPresets.length > 3
            onTriggered: root.startTimerPreset(root.timerPresets[3])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(4)
            visible: root.ctxShowTm && root.timerPresets.length > 4
            onTriggered: root.startTimerPreset(root.timerPresets[4])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(5)
            visible: root.ctxShowTm && root.timerPresets.length > 5
            onTriggered: root.startTimerPreset(root.timerPresets[5])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(6)
            visible: root.ctxShowTm && root.timerPresets.length > 6
            onTriggered: root.startTimerPreset(root.timerPresets[6])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(7)
            visible: root.ctxShowTm && root.timerPresets.length > 7
            onTriggered: root.startTimerPreset(root.timerPresets[7])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(8)
            visible: root.ctxShowTm && root.timerPresets.length > 8
            onTriggered: root.startTimerPreset(root.timerPresets[8])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(9)
            visible: root.ctxShowTm && root.timerPresets.length > 9
            onTriggered: root.startTimerPreset(root.timerPresets[9])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(10)
            visible: root.ctxShowTm && root.timerPresets.length > 10
            onTriggered: root.startTimerPreset(root.timerPresets[10])
        },
        PlasmaCore.Action {
            text: root.timerPresetText(11)
            visible: root.ctxShowTm && root.timerPresets.length > 11
            onTriggered: root.startTimerPreset(root.timerPresets[11])
        },
        PlasmaCore.Action {
            isSeparator: true
            visible: root.ctxShowTm && root.ctxShowPm
        },
        // Pomodoro Category native submenu + Pomodoro presets configured ONLY for that category (up to 12 slots)
        PlasmaCore.Action {
            id: panelPomoCatAction
            text: root.t("modePomodoro") + " — " + root.t("categoryMenu", root.pomodoroCatName)
            icon.name: "tag"
            visible: root.ctxShowPm && root.ctxShowCat
        },
        PlasmaCore.Action {
            text: "      " + root.t("noCategoryPresets")
            visible: root.ctxShowPm && root.pomodoroPresets.length === 0
            enabled: false
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(0)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 0
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[0].focus, root.pomodoroPresets[0].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(1)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 1
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[1].focus, root.pomodoroPresets[1].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(2)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 2
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[2].focus, root.pomodoroPresets[2].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(3)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 3
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[3].focus, root.pomodoroPresets[3].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(4)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 4
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[4].focus, root.pomodoroPresets[4].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(5)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 5
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[5].focus, root.pomodoroPresets[5].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(6)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 6
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[6].focus, root.pomodoroPresets[6].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(7)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 7
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[7].focus, root.pomodoroPresets[7].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(8)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 8
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[8].focus, root.pomodoroPresets[8].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(9)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 9
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[9].focus, root.pomodoroPresets[9].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(10)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 10
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[10].focus, root.pomodoroPresets[10].brk)
        },
        PlasmaCore.Action {
            text: root.pomodoroPresetText(11)
            visible: root.ctxShowPm && root.pomodoroPresets.length > 11
            onTriggered: root.startPomodoroPreset(root.pomodoroPresets[11].focus, root.pomodoroPresets[11].brk)
        }
    ]

    compactRepresentation: CompactRepresentation {
        appletRoot: root
        Component.onCompleted: root.compactVisualRef = this
    }

    fullRepresentation: FullRepresentation {
        appletRoot: root
    }
}
