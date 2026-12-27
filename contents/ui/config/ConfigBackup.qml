import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami

import "../../code/I18n.js" as I18n
import "../../code/TimerEngine.js" as Engine
import "../../code/BackupManager.js" as Backup

KCMUtils.SimpleKCM {
    id: cfgBackup

    // Declare cfg_ properties so imported settings/presets/progress participate in KDE's Apply / Discard transaction
    property string cfg_language: "auto"
    property string cfg_iconClickAction: "toggle"
    property string cfg_textClickAction: "popup"
    property bool cfg_showPanelIcon: true
    property bool cfg_showPanelTime: true
    property bool cfg_showPanelProgressBar: false
    property bool cfg_panelIconProgressRing: true
    property int cfg_panelIconSize: 22
    property string cfg_panelIconSide: "left"
    property string cfg_panelBarPosition: "bottom"
    property int cfg_panelBarWidthPercent: 100
    property int cfg_panelBarThickness: 3
    property int cfg_panelBarOpacity: 100
    property string cfg_panelBarColor: ""
    property int cfg_panelTimeFontScale: 100
    property bool cfg_panelTimeBold: false
    property string cfg_panelTimeColor: ""
    property bool cfg_hidePanelTimeWhenPinned: false
    property bool cfg_hidePanelBarWhenPinned: false
    property bool cfg_showClockAnimation: true
    property string cfg_popupSizePreset: "normal"
    property string cfg_minimalSizePreset: "normal"
    property int cfg_minimalWidth: 0
    property int cfg_minimalHeight: 0
    property string cfg_hubSizePreset: "normal"
    property int cfg_hubWidth: 0
    property int cfg_hubHeight: 0
    property bool cfg_keepTimeOnShrink: true
    property bool cfg_keepProgressBarOnShrink: false
    property bool cfg_keepButtonsOnShrink: false
    property bool cfg_keepToolbarOnShrink: false
    property bool cfg_keepBadgeOnShrink: false
    property bool cfg_keepRingOnShrink: false
    property int cfg_windowProgressBarWidthPercent: 88
    property int cfg_windowProgressBarThickness: 6
    property string cfg_windowBarPosition: "bottom"
    property int cfg_windowBarOpacity: 100
    property string cfg_windowBarColor: ""
    property int cfg_windowTimeFontScale: 100
    property bool cfg_windowTimeBold: true
    property string cfg_windowTimeColor: ""
    property int cfg_windowEdgeMargin: 6
    property int cfg_windowTimeBarSpacing: 6
    property bool cfg_playSoundOnFinish: true
    property string cfg_soundPath: "/usr/share/sounds/freedesktop/stereo/complete.oga"
    property bool cfg_sendNotifications: true
    property bool cfg_notifyStreakBroken: true
    property bool cfg_notifyCategoryRecord: true
    property bool cfg_notifyGlobalRecord: true
    property bool cfg_syncSharedHistory: true
    property bool cfg_syncLiveTimer: true
    property bool cfg_registerAppLauncher: false
    property int cfg_hubFontScale: 100

    property string cfg_defaultMode: "timer"
    property int cfg_lastTimerSeconds: 1500
    property int cfg_lastPomodoroFocusMinutes: 30
    property int cfg_lastPomodoroBreakMinutes: 5
    property int cfg_pomodoroLongBreakMinutes: 15
    property int cfg_pomodoroCyclesBeforeLong: 4
    property bool cfg_stopwatchAllowPause: false
    property string cfg_stopwatchProgressTarget: "record"
    property int cfg_stopwatchGoalMinutes: 30
    property string cfg_breakMode: "proportional"
    property int cfg_flowRatio: 5
    property int cfg_fixedBreakMinutes: 5
    property bool cfg_autoStartBreak: false
    property string cfg_stopwatchSavePolicy: "all"
    property int cfg_stopwatchMinSaveMinutes: 5
    property string cfg_countdownSavePolicy: "all"
    property int cfg_countdownMinSaveMinutes: 5
    property string cfg_activeCategoryId: ""
    property string cfg_timerCategoryId: ""
    property string cfg_pomodoroCategoryId: ""
    property string cfg_stopwatchCategoryId: ""
    property string cfg_categoriesJson: "[]"

    property string cfg_timerPresetsJson: "[900,1500,2700,3600]"
    property string cfg_pomodoroPresetsJson: "[{\"focus\":25,\"brk\":5},{\"focus\":30,\"brk\":5},{\"focus\":50,\"brk\":10},{\"focus\":90,\"brk\":20}]"

    property string cfg_timerStreakRule: "minutes"
    property int cfg_timerStreakMinMinutes: 20
    property int cfg_timerStreakMinSessions: 1
    property string cfg_pomodoroStreakRule: "cycles"
    property int cfg_pomodoroStreakMinCycles: 2
    property int cfg_pomodoroStreakMinMinutes: 25
    property string cfg_stopwatchStreakRule: "extended"
    property int cfg_stopwatchStreakMinMinutes: 25
    property int cfg_stopwatchStreakExtendedMin: 40
    property int cfg_chartWindowDays: 14
    property int cfg_chartProjectionDays: 5
    property string cfg_chartFitMode: "linear"
    property string cfg_chartMetric: "minutes"
    property string cfg_chartGranularity: "auto"
    property string cfg_lastStreaksCategory: "__all__"
    property string cfg_lastHistoryCategory: "__all__"

    property bool cfg_hubShowTimer: true
    property bool cfg_hubShowPomodoro: true
    property bool cfg_hubShowStopwatch: true
    property bool cfg_hubShowStreaks: true
    property bool cfg_hubShowHistory: true
    property bool cfg_streaksShowAll: true
    property bool cfg_streaksShowTimer: true
    property bool cfg_streaksShowPomodoro: true
    property bool cfg_streaksShowStopwatch: true
    property bool cfg_historyShowAll: true
    property bool cfg_historyShowTimer: true
    property bool cfg_historyShowPomodoro: true
    property bool cfg_historyShowStopwatch: true
    property bool cfg_ctxShowSessionControls: true
    property bool cfg_ctxShowStopwatch: true
    property bool cfg_ctxShowTimer: true
    property bool cfg_ctxShowPomodoro: true
    property bool cfg_ctxShowCategories: true
    property bool cfg_ctxShowToggleHub: true
    property bool cfg_ctxShowToggleRing: true
    property bool cfg_ctxShowCycleSize: true
    property bool cfg_ctxShowPin: true
    property bool cfg_ctxShowSettings: true
    property string cfg_lastHubTabId: "timer"
    property string cfg_lastStreaksFilter: "all"
    property string cfg_lastHistoryFilter: "all"
    property string cfg_lastHistorySort: "date_desc"

    property string cfg_sessionsHistoryJson: "[]"
    property string cfg_recordsJson: "{\"stopwatchMaxSec\":0,\"bestStreakTimer\":0,\"bestStreakPomodoro\":0,\"bestStreakStopwatch\":0,\"bestStreakAll\":0}"

    // Internal UI state for export / import feedback and inspected backup
    property string pendingOp: ""       // "export" | "read"
    property string lastTargetFile: ""
    property string statusMessage: ""
    property bool statusIsError: false
    property var detectedInfo: null

    function t(key, a1, a2, a3) {
        return I18n.tr(key, cfg_language || Plasmoid.configuration.language || "auto", a1, a2, a3);
    }

    function snapshotCurrentConfig() {
        var obj = {};
        for (var i = 0; i < Backup.SETTINGS_KEYS.length; i++) {
            var k = Backup.SETTINGS_KEYS[i];
            var propName = "cfg_" + k;
            if (cfgBackup[propName] !== undefined) {
                obj[k] = cfgBackup[propName];
            }
        }
        obj.timerPresetsJson = cfg_timerPresetsJson;
        obj.pomodoroPresetsJson = cfg_pomodoroPresetsJson;
        obj.categoriesJson = cfg_categoriesJson;
        obj.sessionsHistoryJson = cfg_sessionsHistoryJson;
        obj.recordsJson = cfg_recordsJson;
        return obj;
    }

    function applySelectedImport() {
        if (!detectedInfo || !detectedInfo.valid) return;
        var sec = detectedInfo.sections;

        if (impSettingsCheck.checked && detectedInfo.hasSettings && sec.settings) {
            var sKeys = Object.keys(sec.settings);
            for (var i = 0; i < sKeys.length; i++) {
                var key = sKeys[i];
                var prop = "cfg_" + key;
                if (cfgBackup[prop] !== undefined) {
                    cfgBackup[prop] = sec.settings[key];
                }
            }
        }

        if (impPresetsCheck.checked && detectedInfo.hasPresets && sec.presets) {
            if (Array.isArray(sec.presets.timerPresets) && sec.presets.timerPresets.length > 0) {
                cfg_timerPresetsJson = JSON.stringify(sec.presets.timerPresets);
            }
            if (Array.isArray(sec.presets.pomodoroPresets) && sec.presets.pomodoroPresets.length > 0) {
                cfg_pomodoroPresetsJson = JSON.stringify(sec.presets.pomodoroPresets);
            }
            if (Array.isArray(sec.presets.categories) && sec.presets.categories.length > 0) {
                cfg_categoriesJson = JSON.stringify(sec.presets.categories);
            }
        }

        if (impProgressCheck.checked && detectedInfo.hasProgress && sec.progress) {
            if (impMergeProgressCheck.checked) {
                var merged = Backup.mergeProgressData(cfg_sessionsHistoryJson, cfg_recordsJson, sec.progress);
                cfg_sessionsHistoryJson = merged.sessionsHistoryJson;
                cfg_recordsJson = merged.recordsJson;
            } else {
                if (Array.isArray(sec.progress.sessionsHistory)) {
                    cfg_sessionsHistoryJson = JSON.stringify(sec.progress.sessionsHistory);
                }
                if (sec.progress.records && typeof sec.progress.records === "object") {
                    cfg_recordsJson = JSON.stringify(sec.progress.records);
                }
            }
        }

        statusIsError = false;
        statusMessage = t("cfgImportSuccess");
    }

    P5Support.DataSource {
        id: ioSource
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            var exitCode = data["exit code"];
            var outText = data["stdout"] || "";
            var errText = data["stderr"] || "";
            disconnectSource(sourceName);

            if (cfgBackup.pendingOp === "export") {
                if (exitCode === 0) {
                    cfgBackup.statusIsError = false;
                    cfgBackup.statusMessage = cfgBackup.t("cfgExportSuccess", cfgBackup.lastTargetFile);
                } else {
                    cfgBackup.statusIsError = true;
                    cfgBackup.statusMessage = cfgBackup.t("cfgExportError", errText || ("exit " + exitCode));
                }
            } else if (cfgBackup.pendingOp === "read") {
                if (exitCode !== 0 || !outText) {
                    cfgBackup.detectedInfo = null;
                    cfgBackup.statusIsError = true;
                    cfgBackup.statusMessage = cfgBackup.t("cfgImportInvalid");
                } else {
                    var info = Backup.inspectBackup(outText);
                    if (!info.valid) {
                        cfgBackup.detectedInfo = null;
                        cfgBackup.statusIsError = true;
                        cfgBackup.statusMessage = cfgBackup.t("cfgImportInvalid");
                    } else {
                        cfgBackup.detectedInfo = info;
                        impSettingsCheck.checked = info.hasSettings;
                        impPresetsCheck.checked = info.hasPresets;
                        impProgressCheck.checked = info.hasProgress;
                        cfgBackup.statusIsError = false;
                        cfgBackup.statusMessage = "";
                    }
                }
            }
            cfgBackup.pendingOp = "";
        }
    }

    FileDialog {
        id: exportDialog
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: ["JSON Backup (*.json)"]
        onAccepted: {
            var path = Backup.urlToLocalPath(selectedFile);
            if (!path) return;
            cfgBackup.lastTargetFile = path;
            cfgBackup.pendingOp = "export";
            var jsonPayload = Backup.buildBackupPayload(
                cfgBackup.snapshotCurrentConfig(),
                expSettingsCheck.checked,
                expPresetsCheck.checked,
                expProgressCheck.checked
            );
            ioSource.connectSource(Backup.buildWriteCommand(path, jsonPayload));
        }
    }

    FileDialog {
        id: importDialog
        fileMode: FileDialog.OpenFile
        nameFilters: ["JSON Backup (*.json)", "All files (*)"]
        onAccepted: {
            var path = Backup.urlToLocalPath(selectedFile);
            if (!path) return;
            cfgBackup.lastTargetFile = path;
            cfgBackup.pendingOp = "read";
            ioSource.connectSource(Backup.buildReadCommand(path));
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        // ==================== EXPORT SECTION ====================
        Kirigami.Heading {
            level: 3
            text: cfgBackup.t("cfgExportHeader")
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            opacity: 0.8
            text: cfgBackup.t("cfgExportDesc")
        }

        ColumnLayout {
            spacing: 6

            QQC2.CheckBox {
                id: expSettingsCheck
                checked: true
                text: cfgBackup.t("cfgBkSettings")
            }

            QQC2.CheckBox {
                id: expPresetsCheck
                checked: true
                text: cfgBackup.t("cfgBkPresets")
            }

            QQC2.CheckBox {
                id: expProgressCheck
                checked: true
                text: cfgBackup.t("cfgBkProgress")
            }
        }

        QQC2.Button {
            icon.name: "document-export"
            enabled: expSettingsCheck.checked || expPresetsCheck.checked || expProgressCheck.checked
            text: cfgBackup.t("cfgExportBtn")
            onClicked: exportDialog.open()
        }

        Kirigami.Separator {
            Layout.fillWidth: true
        }

        // ==================== IMPORT SECTION ====================
        Kirigami.Heading {
            level: 3
            text: cfgBackup.t("cfgImportHeader")
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            opacity: 0.8
            text: cfgBackup.t("cfgImportDesc")
        }

        QQC2.Button {
            icon.name: "document-open"
            text: cfgBackup.t("cfgSelectFileBtn")
            onClicked: importDialog.open()
        }

        // Detected sections checklist card (shown automatically once a valid backup file is chosen)
        Rectangle {
            Layout.fillWidth: true
            visible: cfgBackup.detectedInfo !== null && cfgBackup.detectedInfo.valid
            implicitHeight: detectedCol.implicitHeight + Kirigami.Units.mediumSpacing * 2
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.08)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.35)

            ColumnLayout {
                id: detectedCol
                anchors.fill: parent
                anchors.margins: Kirigami.Units.mediumSpacing
                spacing: 8

                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WrapAnywhere
                    font.weight: Font.DemiBold
                    text: {
                        var parts = (cfgBackup.lastTargetFile || "").split("/");
                        var baseName = parts.length > 0 ? parts[parts.length - 1] : cfgBackup.lastTargetFile;
                        return cfgBackup.t("cfgDetectedHeader", baseName);
                    }
                }

                QQC2.CheckBox {
                    id: impSettingsCheck
                    visible: cfgBackup.detectedInfo !== null && cfgBackup.detectedInfo.hasSettings
                    text: cfgBackup.detectedInfo
                        ? cfgBackup.t("cfgDetectedSettings", cfgBackup.detectedInfo.settingsCount)
                        : ""
                }

                QQC2.CheckBox {
                    id: impPresetsCheck
                    visible: cfgBackup.detectedInfo !== null && cfgBackup.detectedInfo.hasPresets
                    text: cfgBackup.detectedInfo
                        ? cfgBackup.t(
                            "cfgDetectedPresets",
                            cfgBackup.detectedInfo.timerCount,
                            cfgBackup.detectedInfo.pomoCount,
                            cfgBackup.detectedInfo.catCount || 0
                        )
                        : ""
                }

                QQC2.CheckBox {
                    id: impProgressCheck
                    visible: cfgBackup.detectedInfo !== null && cfgBackup.detectedInfo.hasProgress
                    text: cfgBackup.detectedInfo
                        ? cfgBackup.t(
                            "cfgDetectedProgress",
                            cfgBackup.detectedInfo.sessionsCount,
                            Engine.formatDuration(cfgBackup.detectedInfo.maxRecordSec || 0, false)
                        )
                        : ""
                }

                QQC2.CheckBox {
                    id: impMergeProgressCheck
                    visible: impProgressCheck.visible && impProgressCheck.checked
                    Layout.leftMargin: Kirigami.Units.largeSpacing
                    checked: true
                    text: cfgBackup.t("cfgMergeProgress")
                }

                QQC2.Button {
                    icon.name: "document-import"
                    enabled: (impSettingsCheck.visible && impSettingsCheck.checked)
                        || (impPresetsCheck.visible && impPresetsCheck.checked)
                        || (impProgressCheck.visible && impProgressCheck.checked)
                    text: cfgBackup.t("cfgApplyImportBtn")
                    onClicked: cfgBackup.applySelectedImport()
                }
            }
        }

        // Status Feedback Message
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: cfgBackup.statusMessage.length > 0
            type: cfgBackup.statusIsError ? Kirigami.MessageType.Error : Kirigami.MessageType.Positive
            text: cfgBackup.statusMessage
        }

        Item {
            Layout.fillHeight: true
        }
    }
}
