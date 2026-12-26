pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: panel

    required property Item app

    objectName: "palaceSpeechPreferences"
    width: Math.max(0, Math.min(250, parent.width - 16))
    height: Math.max(0, Math.min(options.implicitHeight + 48, parent.height - 16))
    color: "#f7f8fc"
    radius: 12
    border.color: "#dfe2ee"
    visible: app.preferencesOpen && app.roomUsable
    z: 12
    clip: true

    MouseArea {
        anchors.fill: parent
    }

    Rectangle {
        id: titleStrip
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
        height: 34
        color: "transparent"

        Text {
            anchors {
                left: parent.left
                right: closeButton.left
                leftMargin: 7
                rightMargin: 4
                verticalCenter: parent.verticalCenter
            }
            text: "Speech preferences"
            elide: Text.ElideRight
            color: "#20243b"
            font.bold: true
            font.pixelSize: 14
        }

        ClassicButton {
            id: closeButton
            objectName: "palaceSpeechPreferencesClose"
            anchors.right: parent.right
            width: 24
            height: 24
            anchors.verticalCenter: parent.verticalCenter
            quiet: true
            text: "×"
            hint: "Close speech preferences"
            onClicked: panel.app.preferencesOpen = false
        }
    }

    ScrollView {
        id: scroll
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: titleStrip.bottom; margins: 6 }
        contentWidth: availableWidth
        contentHeight: options.implicitHeight
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        ColumnLayout {
            id: options
            width: scroll.availableWidth
            spacing: 5

            Label {
                text: "Balloon text size"
                color: "#344962"
                font.pixelSize: 12
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: [12, 14, 18]
                    delegate: ClassicButton {
                        required property int modelData
                        objectName: "palaceBalloonTextSize-" + modelData
                        Layout.fillWidth: true
                        text: modelData + " px"
                        hint: "Balloon text size " + modelData + " pixels"
                        checked: panel.app.balloonTextSize === modelData
                        onClicked: panel.app.balloonTextSize = modelData
                    }
                }
            }

            Label {
                text: "Balloon delay"
                color: "#344962"
                font.pixelSize: 12
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: [
                        {value: "slow", label: "Slow"},
                        {value: "normal", label: "Medium"},
                        {value: "fast", label: "Fast"}
                    ]
                    delegate: ClassicButton {
                        required property var modelData
                        objectName: "palaceBalloonDelay-" + modelData.value
                        Layout.fillWidth: true
                        text: modelData.label
                        hint: modelData.label + " balloon delay"
                        checked: panel.app.balloonSpeed === modelData.value
                        onClicked: panel.app.balloonSpeed = modelData.value
                    }
                }
            }

            CheckBox {
                objectName: "palaceTintBalloons"
                Layout.fillWidth: true
                text: "Tinted balloons"
                font.pixelSize: 12
                checked: panel.app.tintBalloons
                onToggled: panel.app.tintBalloons = checked
            }
        }
    }
}
