import QtQuick
import org.kde.notification

QtObject {
    id: notifHelper

    property var primaryCallback: null
    property var secondaryCallback: null

    property NotificationAction actionPrimary: NotificationAction {
        onActivated: {
            if (notifHelper.primaryCallback) {
                notifHelper.primaryCallback();
            }
        }
    }

    property NotificationAction actionSecondary: NotificationAction {
        onActivated: {
            if (notifHelper.secondaryCallback) {
                notifHelper.secondaryCallback();
            }
        }
    }

    property Notification notification: Notification {
        componentName: "plasma_workspace"
        eventId: "notification"
        title: "Focus Timer & Streaks"
        iconName: "chronometer"
        autoDelete: false
    }

    function send(titleText, bodyText, btn1Label, btn1Fn, btn2Label, btn2Fn) {
        notification.title = titleText || "Focus Timer & Streaks";
        notification.text = bodyText || "";
        primaryCallback = btn1Fn || null;
        secondaryCallback = btn2Fn || null;

        var acts = [];
        if (btn1Label && btn1Fn) {
            actionPrimary.label = btn1Label;
            acts.push(actionPrimary);
        }
        if (btn2Label && btn2Fn) {
            actionSecondary.label = btn2Label;
            acts.push(actionSecondary);
        }
        notification.actions = acts;
        notification.sendEvent();
    }
}
