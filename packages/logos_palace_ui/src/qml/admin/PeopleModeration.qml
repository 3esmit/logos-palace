import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../room"

ColumnLayout {
    required property Item app

    spacing: 4

    Text {
        text: "People"
        color: "#20243b"
        font.bold: true
        font.pixelSize: 13
    }
    Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        text: app.selectedModerationUserName().length > 0
            ? "Selected: " + app.selectedModerationUserName()
            : "Select a participant in the People panel."
        color: "#555c76"
        wrapMode: Text.Wrap
        font.pixelSize: 11
    }
    RowLayout {
        Layout.fillWidth: true
        ClassicButton {
            Layout.fillWidth: true
            text: "Delegate"
            enabled: app.canDelegateModerator
                && app.selectedModerationUserId.length === 64
                && app.localUserId.length === 64 && app.localUserId !== app.selectedModerationUserId
                && app.selectedModerationUser() !== null
            onClicked: app.delegateModerator(app.selectedModerationUserId)
        }
        ClassicButton {
            Layout.fillWidth: true
            text: "Ban"
            enabled: app.canBanUser
                && app.selectedModerationUserId.length === 64
                && app.localUserId.length === 64 && app.localUserId !== app.selectedModerationUserId
                && app.selectedModerationUser() !== null
            onClicked: app.banUser(app.selectedModerationUserId)
        }
    }
}
