import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../room"

ColumnLayout {
    required property Item app

    spacing: 4

    Text {
        text: "Props"
        color: "#20243b"
        font.bold: true
        font.pixelSize: 13
    }
    Text {
        Layout.fillWidth: true
        text: app.availablePropId.length > 0
            ? "Assigned prop: " + app.availablePropId
            : "No prop assigned."
        color: "#555c76"
        wrapMode: Text.Wrap
        font.pixelSize: 11
    }
    ClassicButton {
        Layout.fillWidth: true
        text: "Ban assigned prop"
        enabled: app.canBanProp && app.availablePropId.length > 0
        onClicked: app.banProp(app.availablePropId)
    }
}
