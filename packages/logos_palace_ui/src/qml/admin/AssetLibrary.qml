import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../room"
import "../components"

ColumnLayout {
    required property Item app
    signal openAuthoring()

    spacing: 4

    Text {
        text: "Assets"
        color: "#20243b"
        font.bold: true
        font.pixelSize: 13
    }
    Text {
        Layout.fillWidth: true
        visible: app.canManageAssets
        text: app.canManageAssets
            ? "Select, approve, publish, and assign from the asset authoring view."
            : "Read-only. Only the Palace owner can change assets."
        color: "#555c76"
        wrapMode: Text.Wrap
        font.pixelSize: 11
    }
    ClassicButton {
        Layout.fillWidth: true
        text: "Manage assets"
        enabled: app.ready
        onClicked: openAuthoring()
    }
    EmptyState {
        Layout.fillWidth: true
        visible: !app.canManageAssets
        title: "Assets are read-only"
        message: "Only the Palace owner can approve, publish, or assign assets."
        foreground: "#555c76"
    }
}
