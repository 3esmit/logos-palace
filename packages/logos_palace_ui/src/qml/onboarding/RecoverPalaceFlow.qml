import QtQuick
import QtQuick.Layouts

ColumnLayout {
    required property Item app
    visible: app.onboardingMode === "recover"
    Layout.fillWidth: true
    spacing: 6

    Text {
        Layout.fillWidth: true
        text: "Recover Palace"
        color: "#20243b"
        font.bold: true
        font.pixelSize: 24
    }
    Text {
        Layout.fillWidth: true
        text: "Reconnect this profile to its existing Palace and retained Storage catalog."
        color: "#626980"
        wrapMode: Text.Wrap
        font.pixelSize: 14
    }
}
