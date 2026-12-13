import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami

import "../../code/I18n.js" as I18n

KCMUtils.SimpleKCM {
    id: cfgGeneral

    property string cfg_language: "auto"
    property string cfg_iconClickAction: "toggle"
    property string cfg_textClickAction: "popup"
    property alias cfg_showPanelProgressBar: showPanelProgressCheck.checked
    property alias cfg_showClockAnimation: showClockAnimCheck.checked
    property string cfg_popupSizePreset: "normal"
    property alias cfg_sendNotifications: sendNotificationsCheck.checked
    property alias cfg_playSoundOnFinish: playSoundCheck.checked
    property alias cfg_soundPath: soundPathField.text

    function t(key) {
        return I18n.tr(key, cfg_language);
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: langCombo
            Kirigami.FormData.label: cfgGeneral.t("cfgLanguage")
            model: [
                { value: "auto", text: cfgGeneral.t("cfgLangAuto") },
                { value: "es", text: cfgGeneral.t("cfgLangEs") },
                { value: "en", text: cfgGeneral.t("cfgLangEn") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgGeneral.cfg_language === "es" ? 1 : (cfgGeneral.cfg_language === "en" ? 2 : 0)
            onActivated: cfgGeneral.cfg_language = currentValue
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgGeneral.t("cfgIconClick")
            model: [
                { value: "toggle", text: cfgGeneral.t("cfgActionToggle") },
                { value: "popup", text: cfgGeneral.t("cfgActionPopup") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgGeneral.cfg_iconClickAction === "popup" ? 1 : 0
            onActivated: cfgGeneral.cfg_iconClickAction = currentValue
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgGeneral.t("cfgTextClick")
            model: [
                { value: "popup", text: cfgGeneral.t("cfgActionPopup") },
                { value: "toggle", text: cfgGeneral.t("cfgActionToggle") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgGeneral.cfg_textClickAction === "toggle" ? 1 : 0
            onActivated: cfgGeneral.cfg_textClickAction = currentValue
        }

        QQC2.CheckBox {
            id: showPanelProgressCheck
            Kirigami.FormData.label: cfgGeneral.t("cfgShowPanelBar")
        }

        QQC2.CheckBox {
            id: showClockAnimCheck
            Kirigami.FormData.label: cfgGeneral.t("cfgShowClockAnim")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgGeneral.t("cfgPopupSize")
            model: [
                { value: "compact", text: cfgGeneral.t("cfgSizeCompact") },
                { value: "normal", text: cfgGeneral.t("cfgSizeNormal") },
                { value: "large", text: cfgGeneral.t("cfgSizeLarge") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgGeneral.cfg_popupSizePreset === "compact" ? 0 : (cfgGeneral.cfg_popupSizePreset === "large" ? 2 : 1)
            onActivated: cfgGeneral.cfg_popupSizePreset = currentValue
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            id: sendNotificationsCheck
            Kirigami.FormData.label: cfgGeneral.t("cfgNotifications")
        }

        QQC2.CheckBox {
            id: playSoundCheck
            Kirigami.FormData.label: cfgGeneral.t("cfgPlaySound")
        }

        QQC2.TextField {
            id: soundPathField
            Layout.fillWidth: true
            enabled: playSoundCheck.checked
            Kirigami.FormData.label: cfgGeneral.t("cfgSoundPath")
        }
    }
}
