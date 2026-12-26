import QtQuick
import QtQuick.Layouts

ColumnLayout {
    required property Item app
    visible: app.onboardingMode === "create"
    Layout.fillWidth: true
    spacing: 6

    Text {
        Layout.fillWidth: true
        text: "Create Palace"
        color: "#20243b"
        font.bold: true
        font.pixelSize: 24
    }
    Text {
        Layout.fillWidth: true
        text: "Choose a title, then prepare the Atrium and Lounge rooms."
        color: "#626980"
        wrapMode: Text.Wrap
        font.pixelSize: 14
    }
}
