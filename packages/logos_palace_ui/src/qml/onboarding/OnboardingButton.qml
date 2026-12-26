import QtQuick
import QtQuick.Controls

Button {
    id: control

    property bool primary: false

    implicitHeight: 42
    leftPadding: 14
    rightPadding: 14
    font.pixelSize: 13
    font.weight: Font.DemiBold
    focusPolicy: Qt.StrongFocus

    background: Rectangle {
        radius: 8
        color: !control.enabled ? "#ebeaf3"
            : control.primary ? (control.down ? "#4335b4" : control.hovered ? "#4c3cc8" : "#5646d9")
            : control.down ? "#e6e3fa" : control.hovered ? "#f0eefe" : "#ffffff"
        border.width: control.visualFocus ? 2 : 1
        border.color: control.visualFocus ? (control.primary ? "#a9a0f6" : "#5646d9")
            : control.primary && control.enabled ? "transparent" : "#dfe2ee"
    }

    contentItem: Text {
        text: control.text
        textFormat: Text.PlainText
        font: control.font
        color: !control.enabled ? "#626980" : control.primary ? "#ffffff" : "#20243b"
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
