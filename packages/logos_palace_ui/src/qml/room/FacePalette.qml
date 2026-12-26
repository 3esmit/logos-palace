pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

Rectangle {
    id: palette

    required property Item app
    objectName: "palaceFacePalette"
    width: Math.max(0, Math.min(272, parent.width - 16))
    height: Math.max(0, Math.min(content.height, parent.height - 16))
    color: "#f7f8fc"
    border.color: "#dfe2ee"
    radius: 12
    visible: app.faceOpen
    z: 12

    // This is a public gesture sent via Core. Only the returned participant
    // projection controls what is drawn in the scene.
    readonly property bool hasAvatarEditor: typeof app.avatarEditorOpen === "boolean"
    readonly property string scope: app.roomScope
    readonly property string currentFace: String(app.localParticipant.face || "happy")
    readonly property string currentColor: String(app.localParticipant.faceColor || "yellow")
    // The picker can receive two clicks before Core updates its projection.
    // Combine them without changing the avatar in the scene.
    readonly property var faces: ["happy", "sad", "neutral", "wink", "angry"]
    readonly property var colors: ["yellow", "peach", "pink", "lilac", "blue", "mint"]
    property var pending: null
    property int selectionRevision: 0
    readonly property string expression: pending ? pending.face : currentFace
    readonly property string faceColor: pending ? pending.color : currentColor
    readonly property bool confirmed: pending !== null &&
        pending.face === currentFace && pending.color === currentColor
    function clearConfirmedChoice() {
        if (confirmed)
            pending = null
    }
    onConfirmedChanged: if (confirmed) Qt.callLater(clearConfirmedChoice)
    onScopeChanged: {
        ++selectionRevision
        timeout.stop()
        pending = null
    }
    Timer {
        id: timeout
        interval: 4000
        onTriggered: {
            ++palette.selectionRevision
            palette.pending = null
        }
    }

    function choose(face, color, onAccepted) {
        if (!app.roomUsable || !scope)
            return
        const revision = ++selectionRevision
        const choice = {face: face, color: color}
        pending = choice
        timeout.restart()
        app.sendSpeech("/face " + face + " " + color, function() {
            if (selectionRevision === revision && app.roomUsable && onAccepted)
                onAccepted()
        }, function() {
            if (pending === choice)
                pending = null
        })
    }

    MouseArea { anchors.fill: parent }
    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: content.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        Item {
            id: content
            width: palette.width
            height: palette.hasAvatarEditor ? avatarButton.y + avatarButton.height + 10 : looks.y + looks.height + 10
            Rectangle {
                color: "transparent"
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 5 }
                height: 30
                Text {
                    anchors { left: parent.left; leftMargin: 7; verticalCenter: parent.verticalCenter }
                    text: "Choose your face"
                    font.weight: Font.DemiBold
                    font.pixelSize: 15
                    color: "#20243b"
                }
                ClassicButton {
                    anchors.right: parent.right
                    width: 28
                    height: 28
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    hint: "Close faces"
                    onClicked: palette.app.faceOpen = false
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 40
                spacing: 4
                Repeater {
                    model: palette.faces
                    delegate: ClassicButton {
                        id: choice
                        required property string modelData
                        required property int index
                        objectName: "palaceFace-" + modelData
                        hint: modelData + "  " + [":)", ":(", ":|", ";)", ":["][index]
                        width: Math.max(0, Math.floor((palette.width - 36) / 5))
                        height: 46
                        checked: palette.expression === modelData
                        contentItem: Roundhead {
                            expression: choice.modelData
                            faceColor: palette.faceColor
                        }
                        onClicked: palette.choose(modelData, palette.faceColor)
                    }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 92
                spacing: 5
                Repeater {
                    model: palette.colors
                    delegate: ClassicButton {
                        id: swatch
                        required property string modelData
                        objectName: "palaceColor-" + modelData
                        width: Math.max(0, Math.floor((palette.width - 45) / 6))
                        height: 27
                        hint: modelData
                        checked: palette.faceColor === modelData
                        contentItem: Rectangle {
                            color: sample.fill
                            border.color: swatch.checked ? "#5646d9" : "#dfe2ee"
                            radius: 6
                            Roundhead { id: sample; visible: false; faceColor: swatch.modelData }
                        }
                        onClicked: palette.choose(palette.expression, modelData)
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 125
                width: Math.max(0, parent.width - 20)
                text: ":)  :(  :|  ;)  :[  in public chat"
                color: "#626980"
                font.pixelSize: 11
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }
            SavedLooks {
                id: looks
                app: palette.app
                facePicker: palette
                anchors { left: parent.left; right: parent.right; margins: 10 }
                y: 149
            }
            ClassicButton {
                id: avatarButton
                objectName: "palaceOpenAvatarEditor"
                anchors.horizontalCenter: parent.horizontalCenter
                y: looks.y + looks.height + 9
                width: Math.max(0, Math.min(160, parent.width - 16))
                text: "Open avatar studio"
                visible: palette.hasAvatarEditor
                onClicked: {
                    palette.app.faceOpen = false
                    palette.app.avatarEditorOpen = true
                }
            }
        }
    }
}
