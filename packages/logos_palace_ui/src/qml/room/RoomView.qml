pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: roomView
    required property Item app
    readonly property real canvasWidth: roomCanvas.width
    readonly property real canvasHeight: roomCanvas.height
    readonly property bool drawingActive: app.drawOpen && app.showDrawings

    objectName: "palaceRoomView"
    Layout.fillWidth: true
    Layout.fillHeight: true
    enabled: app.roomUsable
    clip: true
    Accessible.name: "Room. Use the arrow keys to move, Tab to chat."
    Keys.onPressed: function(event) {
        if (!activeFocus)
            return
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Return)
            app.focusChat()
        else if (event.key === Qt.Key_Left)
            app.nudge(-1, 0)
        else if (event.key === Qt.Key_Right)
            app.nudge(1, 0)
        else if (event.key === Qt.Key_Up)
            app.nudge(0, -1)
        else if (event.key === Qt.Key_Down)
            app.nudge(0, 1)
        else
            return
        event.accepted = true
    }

    Rectangle {
        anchors.fill: parent
        color: "#172334"
        border.color: roomView.activeFocus ? "#77bcff" : "#344963"
        border.width: 2
    }

    Image {
        id: roomBackground
        objectName: "palaceRoomBackground"
        anchors.fill: parent
        source: /^[0-9a-f]{64}$/.test(roomView.app.roomBackgroundHandle)
            ? "image://basecamp-verified/" + roomView.app.roomBackgroundHandle : ""
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    Rectangle {
        objectName: "palaceRoomBackgroundPlaceholder"
        anchors.fill: parent
        color: "#263951"
        visible: roomBackground.status !== Image.Ready
        Text {
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            text: roomBackground.status === Image.Loading ? "Loading verified background…"
                : "Room background unavailable"
            color: "#c7d9ee"
            font.pixelSize: 12
            elide: Text.ElideRight
        }
    }

    Rectangle {
        objectName: "palaceCommunityTint"
        anchors.fill: parent
        color: {
            switch (roomView.app.communityTheme) {
            case "dusk": return "#51bb4d24"
            case "ocean": return "#550660ad"
            case "forest": return "#56084f31"
            case "plum": return "#57842e99"
            default: return "transparent"
            }
        }
    }

    Item {
        id: roomCanvas
        objectName: "palaceRoomCanvas"
        anchors.centerIn: parent
        width: roomBackground.status === Image.Ready ? roomBackground.paintedWidth : parent.width
        height: roomBackground.status === Image.Ready ? roomBackground.paintedHeight : parent.height

        MouseArea {
            objectName: "palaceRoomMoveSurface"
            anchors.fill: parent
            z: 2
            enabled: !roomView.drawingActive
            acceptedButtons: Qt.LeftButton
            onClicked: function(mouse) {
                var coordinate = roomView.app.canvasPixelsToProtocol(
                    mouse.x, mouse.y)
                roomView.app.moveAvatar(coordinate.x, coordinate.y)
                roomView.app.focusChatWhenUnobstructed()
            }
        }

        DrawingLayer {
            anchors.fill: parent
            app: roomView.app
            z: 3
        }

        Item {
            objectName: "palaceParticipants"
            anchors.fill: parent
            enabled: !roomView.drawingActive
            z: 4

            Repeater {
                model: roomView.app.participants.length
                delegate: ParticipantView {
                    required property int index
                    app: roomView.app
                    participant: roomView.app.participants[index] || ({})
                    participantIndex: index
                    participantCount: roomView.app.participants.length
                }
            }
        }

        Button {
            id: roomDoor
            objectName: "palaceRoomDoor"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: roomView.app.roomCanvasDoorBottomMargin
            width: 150
            height: roomView.app.roomCanvasDoorHeight
            text: roomView.app.doorLabel
            font.bold: true
            font.pixelSize: 12
            Accessible.name: text
            enabled: roomView.app.canUseDoor
            z: 10
            background: Rectangle {
                radius: 14
                color: roomDoor.down ? "#5646d9" : "#ee282443"
                border.color: roomDoor.hovered || roomDoor.visualFocus ? "#ffe595" : "white"
                border.width: roomDoor.hovered || roomDoor.visualFocus ? 2 : 1
            }
            contentItem: Text {
                text: roomDoor.enabled ? roomDoor.text + "  →" : roomDoor.text
                color: "white"
                font: roomDoor.font
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            onClicked: roomView.app.takeDoor()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: "#77bcff"
        border.width: 2
        visible: roomView.activeFocus
    }
}
