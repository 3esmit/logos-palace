pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: toolbar

    required property Item app
    objectName: "palaceToolbox"
    Layout.fillWidth: true
    required property Item dockHost
    readonly property real dockWidth: modes.width + moves.width + tools.spacing
        + (props.visible ? props.width + tools.spacing : 0)
    readonly property real dockHeight: tools.implicitHeight
    Layout.preferredHeight: nav.implicitHeight + 16
    color: "#ffffff"

    component Tool: ClassicButton {
        quiet: true
        height: 36
        font.pixelSize: 13
        iconOnly: toolbar.width < 980
    }

    Flow {
        id: nav
        anchors { left: parent.left; top: parent.top; margins: 8 }
        width: parent.width - 16
        spacing: 4

        Row {
            spacing: 9
            Rectangle {
                width: 36
                height: 36
                radius: 11
                gradient: Gradient {
                    GradientStop { position: 0; color: "#7963f6" }
                    GradientStop { position: 1; color: "#4937c4" }
                }
                Canvas {
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        ctx.fillStyle = "#ffffff"
                        ctx.path = "M7 12 L13 16 L18 8 L23 16 L29 12 L26 23 L10 23 Z M10 25 H26 V27 H10 Z"
                        ctx.fill()
                    }
                }
            }
            Text {
                visible: toolbar.width >= 660
                text: "Palace"
                font.pixelSize: 19
                font.bold: true
                font.letterSpacing: -0.6
                color: "#22243e"
                height: 36
                verticalAlignment: Text.AlignVCenter
                rightPadding: 14
            }
        }
        Tool {
            glyph: "M3 3H10V10H3Z M14 3H21V10H14Z M3 14H10V21H3Z M14 14H21V21H14Z"
            objectName: "palaceToolboxRooms"
            text: "Rooms"
            hint: "Room list  (Ctrl+G)"
            Accessible.name: "Rooms"
            checked: toolbar.app.roomListOpen
            onClicked: toolbar.app.roomListOpen = !toolbar.app.roomListOpen
        }
        Tool {
            iconOnly: true
            glyph: "M10 4H4V20H10 M9 12H21 M16 7L21 12L16 17"
            objectName: "palaceToolboxDoor"
            text: "Exit →"
            Accessible.name: "Door / room exit"
            hint: toolbar.app.doorLabel
            enabled: toolbar.app.canUseDoor
            onClicked: toolbar.app.takeDoor()
        }
        Tool {
            glyph: "M13 8A4 4 0 1 1 5 8A4 4 0 1 1 13 8 M2 20Q2 14 9 14Q16 14 16 20 M17 5Q22 8 17 11 M18 15Q22 16 22 20"
            objectName: "palaceUserListToggle"
            text: "Users"
            hint: "People in this room  (Ctrl+F)"
            Accessible.name: "User list"
            checked: toolbar.app.userListOpen
            onClicked: toolbar.app.userListOpen = !toolbar.app.userListOpen
        }
        Tool {
            iconOnly: toolbar.width < 980 && !toolbar.app.unreadWhispers.length
            glyph: "M7 17L3 21V7Q3 4 6 4H18Q21 4 21 7V14Q21 17 18 17Z M8 9H16 M8 12.5H13"
            objectName: "palaceWhisperToggle"
            text: "Whisper" + (toolbar.app.unreadWhispers.length
                ? " (" + toolbar.app.unreadWhispers.length + ")" : "")
            hint: "Send a private message"
            checked: toolbar.app.whisperOpen
            onClicked: {
                if (toolbar.app.whisperOpen)
                    toolbar.app.whisperOpen = false
                else {
                    const next = toolbar.app.unreadWhispers[0]
                    toolbar.app.openWhisper(next ? next.senderId : "")
                }
            }
        }
        Tool {
            glyph: "M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12 M8 14Q12 19 16 14 M9 9V10 M15 9V10"
            objectName: "palaceFaceToggle"
            text: "Faces"
            checked: toolbar.app.faceOpen
            hint: "Change your expression and color"
            onClicked: toolbar.app.faceOpen = !toolbar.app.faceOpen
        }
        Tool {
            glyph: "M3 6L8 3Q12 10 16 3L21 6L19 11L17 10V21H7V10L5 11Z"
            objectName: "palaceAvatarToggle"
            text: "Avatar"
            checked: toolbar.app.avatarEditorOpen
            hint: "Edit your avatar and wear accessories"
            onClicked: toolbar.app.avatarEditorOpen = !toolbar.app.avatarEditorOpen
        }
        Tool {
            glyph: "M3 21L4 16L17 3Q18 2 19 3L21 5Q22 6 21 7L8 20Z M15 5L19 9 M4 16L8 20"
            objectName: "palaceDrawToggle"
            text: "Draw"
            checked: toolbar.app.drawOpen
            hint: "Draw in this room  (Ctrl+D)"
            onClicked: toolbar.app.drawOpen = !toolbar.app.drawOpen
        }
        Rectangle {
            width: 1
            height: 36
            color: "#e2e4ef"
            visible: toolbar.width >= 980
        }
        Tool {
            iconOnly: true
            glyph: "M3 11A9 9 0 1 1 5 18 M3 5V11H9 M12 7V12L15 14"
            objectName: "palaceLogToggle"
            text: "Log"
            hint: "Room log  (Ctrl+L)"
            checked: toolbar.app.logOpen
            onClicked: toolbar.app.logOpen = !toolbar.app.logOpen
        }
        Tool {
            iconOnly: true
            glyph: "M3 5Q3 4 5 4H19Q21 4 21 6V18Q21 20 19 20H5Q3 20 3 18Z M7 9H17 M7 14H12"
            objectName: "palaceNamesToggle"
            text: "Names"
            checked: toolbar.app.showNames
            hint: "Show name tags"
            onClicked: toolbar.app.showNames = !toolbar.app.showNames
        }
        Tool {
            iconOnly: true
            glyph: "M3 9H7L12 5V19L7 15H3Z M16 8Q20 12 16 16 M19 5Q26 12 19 19"
            objectName: "palaceSoundsToggle"
            text: "Sounds"
            checked: toolbar.app.soundsOpen
            hint: "Room sounds  (Ctrl+Y)"
            onClicked: toolbar.app.soundsOpen = !toolbar.app.soundsOpen
        }
        Tool {
            iconOnly: true
            glyph: "M3 7H7 M13 7H21 M3 17H12 M18 17H21 M13 7A3 3 0 1 1 7 7A3 3 0 1 1 13 7 M18 17A3 3 0 1 1 12 17A3 3 0 1 1 18 17"
            objectName: "palacePreferencesToggle"
            text: "Display"
            checked: toolbar.app.preferencesOpen
            hint: "Balloon size, color and delay"
            onClicked: toolbar.app.preferencesOpen = !toolbar.app.preferencesOpen
        }
        Tool {
            iconOnly: true
            glyph: "M3 6Q3 4 5 4H19Q21 4 21 6V18Q21 20 19 20H5Q3 20 3 18Z M3 17L9 11L13 15L16 12L21 17 M16 8H16.5"
            objectName: "palaceBackgroundModerationButton"
            text: "Assets"
            Accessible.name: "Assets"
            hint: toolbar.app.canManageAssets ? "Manage room assets"
                : toolbar.app.assetAuthoringReadOnlyMessage()
            onClicked: toolbar.app.adminDrawerOpen = true
        }
    }

    Flow {
        id: tools
        parent: toolbar.dockHost
        anchors.centerIn: parent
        width: Math.min(parent.width, toolbar.dockWidth)
        spacing: 8
        Row {
            id: modes
            spacing: 1
            Repeater {
                model: [
                    { mode: "Talk", prefix: "", help: "Normal speech" },
                    { mode: "Shout", prefix: "!", help: "!  Shout" },
                    { mode: "Think", prefix: ":", help: ":  Think" },
                    { mode: "Sign", prefix: "^", help: "^  Hold a sign until you move or speak" }
                ]
                delegate: ClassicButton {
                    quiet: true
                    required property var modelData
                    objectName: "palaceBalloon" + modelData.mode
                    text: modelData.mode
                    hint: modelData.help
                    checked: toolbar.app.balloonPrefix === modelData.prefix
                    onClicked: {
                        toolbar.app.balloonPrefix = modelData.prefix
                        toolbar.app.focusChat()
                    }
                }
            }
        }
        Row {
            id: moves
            spacing: 1
            ClassicButton {
                quiet: true
                objectName: "palaceMoveLeft"
                text: "←"
                Accessible.name: "Move left"
                onClicked: toolbar.app.nudge(-1, 0)
            }
            ClassicButton {
                quiet: true
                objectName: "palaceMoveUp"
                text: "↑"
                Accessible.name: "Move up"
                onClicked: toolbar.app.nudge(0, -1)
            }
            ClassicButton {
                quiet: true
                objectName: "palaceMoveDown"
                text: "↓"
                Accessible.name: "Move down"
                onClicked: toolbar.app.nudge(0, 1)
            }
            ClassicButton {
                quiet: true
                objectName: "palaceMoveRight"
                text: "→"
                Accessible.name: "Move right"
                onClicked: toolbar.app.nudge(1, 0)
            }
        }
        Row {
            id: props
            spacing: 2
            ClassicButton {
                quiet: true
                objectName: "palaceWearAssignedProp"
                visible: !toolbar.app.localWornPropId || toolbar.app.localWornPropId !== toolbar.app.availablePropId
                text: "Wear"
                Accessible.name: "Wear assigned prop"
                enabled: toolbar.app.availablePropId.length > 0
                    && toolbar.app.localWornPropId !== toolbar.app.availablePropId
                onClicked: toolbar.app.wearProp(toolbar.app.availablePropId)
            }
            ClassicButton {
                quiet: true
                objectName: "palaceRemoveAssignedProp"
                visible: toolbar.app.localWornPropId.length > 0
                text: "Remove"
                Accessible.name: "Remove worn prop"
                enabled: toolbar.app.localWornPropId.length > 0
                onClicked: toolbar.app.removeProp(toolbar.app.localWornPropId)
            }

        }
    }
    Rectangle {
        objectName: "palaceLocalDevelopmentIndicator"
        parent: nav
        radius: 8
        visible: toolbar.app.localDevelopmentMode
        width: Math.min(toolbar.width - 12, localDevelopmentIndicatorText.implicitWidth + 12)
        height: 28
        color: "#fff1c9"
        border.color: "#b69551"
        Text {
            id: localDevelopmentIndicatorText
            anchors.centerIn: parent
            text: "Local development · public finality unavailable"
            color: "#593b05"
            font.pixelSize: 11
        }
    }
}
