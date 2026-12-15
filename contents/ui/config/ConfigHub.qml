import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami

import "../../code/I18n.js" as I18n

KCMUtils.SimpleKCM {
    id: cfgHub

    property alias cfg_hubShowTimer: hubTimerCheck.checked
    property alias cfg_hubShowPomodoro: hubPomoCheck.checked
    property alias cfg_hubShowStopwatch: hubSwCheck.checked
    property alias cfg_hubShowStreaks: hubStreaksCheck.checked
    property alias cfg_hubShowHistory: hubHistoryCheck.checked

    property alias cfg_streaksShowAll: streaksAllCheck.checked
    property alias cfg_streaksShowTimer: streaksTimerCheck.checked
    property alias cfg_streaksShowPomodoro: streaksPomoCheck.checked
    property alias cfg_streaksShowStopwatch: streaksSwCheck.checked

    property alias cfg_historyShowAll: histAllCheck.checked
    property alias cfg_historyShowTimer: histTimerCheck.checked
    property alias cfg_historyShowPomodoro: histPomoCheck.checked
    property alias cfg_historyShowStopwatch: histSwCheck.checked

    property alias cfg_ctxShowSessionControls: ctxSessionCheck.checked
    property alias cfg_ctxShowStopwatch: ctxSwCheck.checked
    property alias cfg_ctxShowTimer: ctxTimerCheck.checked
    property alias cfg_ctxShowPomodoro: ctxPomoCheck.checked
    property alias cfg_ctxShowCategories: ctxCatCheck.checked
    property alias cfg_ctxShowToggleHub: ctxToggleHubCheck.checked
    property alias cfg_ctxShowToggleRing: ctxToggleRingCheck.checked
    property alias cfg_ctxShowCycleSize: ctxCycleSizeCheck.checked
    property alias cfg_ctxShowPin: ctxPinCheck.checked
    property alias cfg_ctxShowSettings: ctxSettingsCheck.checked

    property string cfg_language: "auto"

    function t(key) {
        var lang = cfg_language;
        if (lang === "auto" && typeof Plasmoid !== "undefined" && Plasmoid && Plasmoid.configuration) {
            lang = Plasmoid.configuration.language || "auto";
        }
        return I18n.tr(key, lang);
    }

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgHub.t("cfgHubTabsSection")
        }

        ColumnLayout {
            Kirigami.FormData.label: cfgHub.t("cfgShowShort")
            spacing: 4

            QQC2.CheckBox {
                id: hubTimerCheck
                text: cfgHub.t("modeTimer")
            }

            QQC2.CheckBox {
                id: hubPomoCheck
                text: cfgHub.t("modePomodoro")
            }

            QQC2.CheckBox {
                id: hubSwCheck
                text: cfgHub.t("modeStopwatch")
            }

            QQC2.CheckBox {
                id: hubStreaksCheck
                text: cfgHub.t("tabStreaks")
            }

            QQC2.CheckBox {
                id: hubHistoryCheck
                text: cfgHub.t("tabHistory")
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgHub.t("cfgStreaksFiltersSection")
        }

        ColumnLayout {
            Kirigami.FormData.label: cfgHub.t("cfgShowShort")
            spacing: 4

            QQC2.CheckBox {
                id: streaksAllCheck
                text: cfgHub.t("cfgShowAllFilter")
            }

            QQC2.CheckBox {
                id: streaksTimerCheck
                text: cfgHub.t("modeTimer")
            }

            QQC2.CheckBox {
                id: streaksPomoCheck
                text: cfgHub.t("modePomodoro")
            }

            QQC2.CheckBox {
                id: streaksSwCheck
                text: cfgHub.t("modeStopwatch")
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgHub.t("cfgHistoryFiltersSection")
        }

        ColumnLayout {
            Kirigami.FormData.label: cfgHub.t("cfgShowShort")
            spacing: 4

            QQC2.CheckBox {
                id: histAllCheck
                text: cfgHub.t("cfgShowAllFilter")
            }

            QQC2.CheckBox {
                id: histTimerCheck
                text: cfgHub.t("modeTimer")
            }

            QQC2.CheckBox {
                id: histPomoCheck
                text: cfgHub.t("modePomodoro")
            }

            QQC2.CheckBox {
                id: histSwCheck
                text: cfgHub.t("modeStopwatch")
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgHub.t("cfgCtxModesSection")
        }

        ColumnLayout {
            Kirigami.FormData.label: cfgHub.t("cfgShowShort")
            spacing: 4

            QQC2.CheckBox {
                id: ctxSwCheck
                text: cfgHub.t("modeStopwatch")
            }

            QQC2.CheckBox {
                id: ctxTimerCheck
                text: cfgHub.t("modeTimer")
            }

            QQC2.CheckBox {
                id: ctxPomoCheck
                text: cfgHub.t("modePomodoro")
            }

            QQC2.CheckBox {
                id: ctxCatCheck
                text: cfgHub.t("cfgCtxCategories")
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgHub.t("cfgCtxOtherSection")
        }

        ColumnLayout {
            Kirigami.FormData.label: cfgHub.t("cfgShowShort")
            spacing: 4

            QQC2.CheckBox {
                id: ctxSessionCheck
                text: cfgHub.t("cfgCtxSessionControls")
            }

            QQC2.CheckBox {
                id: ctxToggleHubCheck
                text: cfgHub.t("cfgCtxToggleHub")
            }

            QQC2.CheckBox {
                id: ctxToggleRingCheck
                text: cfgHub.t("cfgCtxToggleRing")
            }

            QQC2.CheckBox {
                id: ctxCycleSizeCheck
                text: cfgHub.t("cfgCtxCycleSize")
            }

            QQC2.CheckBox {
                id: ctxPinCheck
                text: cfgHub.t("cfgCtxPin")
            }

            QQC2.CheckBox {
                id: ctxSettingsCheck
                text: cfgHub.t("cfgCtxSettings")
            }
        }
    }
}
