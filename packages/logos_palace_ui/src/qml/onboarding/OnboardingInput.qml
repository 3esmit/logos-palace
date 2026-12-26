import QtQuick
import QtQuick.Controls

TextField {
    id: control

    implicitHeight: 42
    leftPadding: 12
    rightPadding: 12
    color: enabled ? "#20243b" : "#626980"
    placeholderTextColor: "#626980"
    selectionColor: "#5646d9"
    selectedTextColor: "#ffffff"
    font.pixelSize: 14

    background: Rectangle {
        radius: 8
        color: control.enabled ? "#ffffff" : "#f0f1f7"
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? "#5646d9" : "#dfe2ee"
    }
}
