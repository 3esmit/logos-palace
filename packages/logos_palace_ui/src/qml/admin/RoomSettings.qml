import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../room"

ColumnLayout {
    required property Item app
    signal openAssets()

    spacing: 5

    Text {
        text: "Room"
        color: "#20243b"
        font.bold: true
        font.pixelSize: 13
    }
    Text {
        Layout.fillWidth: true
        text: app.roomTitle + (app.roomLocked ? " is locked" : " is open")
        color: "#555c76"
        wrapMode: Text.Wrap
        font.pixelSize: 11
    }
    ClassicButton {
        objectName: "palaceAdminRoomLock"
        Layout.fillWidth: true
        text: app.roomLocked ? "Unlock room" : "Lock room"
        enabled: app.canSetRoomLock
        onClicked: app.setRoomLocked(app.roomTitle, !app.roomLocked)
    }
    ClassicButton {
        objectName: "palaceAdminOpenAssets"
        primary: true
        Layout.fillWidth: true
        text: "Open asset authoring"
        enabled: app.ready
        onClicked: openAssets()
    }
}
