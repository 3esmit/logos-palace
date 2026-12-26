pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: sounds

    required property Item app
    readonly property string scope: app.roomScope
    readonly property bool available: player.status === Loader.Ready && !!player.item && player.item.available
    property string selection: "pop"
    objectName: "palaceRoomSounds"
    width: Math.max(0, Math.min(268, parent.width - 16))
    height: Math.max(0, Math.min(content.implicitHeight + 50, parent.height - 16))
    color: "#f7f8fc"
    radius: 12
    border.color: "#dfe2ee"
    visible: app.soundsOpen
    clip: true
    z: 12

    Loader {
        id: player
        objectName: "palaceAudioLoader"
        active: sounds.app.soundsEnabled && sounds.app.roomUsable
        source: "audio/EffectPlayer.qml"
    }
    Timer { id: cooldown; interval: 1400 }
    onScopeChanged: {
        cooldown.stop()
        if (player.item)
            player.item.stop()
    }

    // The log already filters muted users and duplicate events. Do not play
    // delayed outbox traffic or the room's earlier conversation on arrival.
    function observe(text, createdAt) {
        if (!available || !scope || cooldown.running)
            return
        const age = Date.now() / 1000 - createdAt
        const cue = /^\)(pop|boom|crunch|applause)(?: |$)/.exec(text)
        if (cue && age >= -2 && age <= 6) {
            cooldown.start()
            player.item.play(cue[1])
        }
    }

    MouseArea { anchors.fill: parent }
    Rectangle {
        id: title
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
        height: 34
        color: "transparent"
        Text {
            anchors { left: parent.left; leftMargin: 7; verticalCenter: parent.verticalCenter }
            text: "Room sounds"
            font.bold: true
            color: "#20243b"
            font.pixelSize: 14
        }
        ClassicButton {
            anchors.right: parent.right
            width: 24
            height: 24
            anchors.verticalCenter: parent.verticalCenter
            quiet: true
            text: "×"
            hint: "Close sounds"
            onClicked: sounds.app.soundsOpen = false
        }
    }
    Flickable {
        anchors { left: parent.left; right: parent.right; top: title.bottom; bottom: parent.bottom; margins: 7 }
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        ColumnLayout {
            id: content
            width: parent.width
            spacing: 5
            CheckBox {
                objectName: "palaceListen"
                text: "Hear room sounds  (Ctrl+S)"
                font.pixelSize: 12
                checked: sounds.app.soundsEnabled
                onToggled: sounds.app.soundsEnabled = checked
            }
            Text {
                Layout.fillWidth: true
                font.pixelSize: 12
                wrapMode: Text.Wrap
                color: "#344962"
                text: !sounds.app.soundsEnabled ? "Listening is off on this device."
                    : player.status === Loader.Error ? "Qt Multimedia is unavailable."
                    : !sounds.available ? "No audio output available."
                    : player.item && player.item.failed ? "This device could not play that sound."
                    : "Only new messages from unmuted people play sounds."
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 4
                rowSpacing: 4
                Repeater {
                    model: ["pop", "boom", "crunch", "applause"]
                    delegate: ClassicButton {
                        required property string modelData
                        objectName: "palaceSound-" + modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 100
                        text: modelData[0].toUpperCase() + modelData.slice(1)
                        checked: sounds.selection === modelData
                        onClicked: sounds.selection = modelData
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: "Public chat shortcut   )" + sounds.selection
                font.pixelSize: 12
                color: "#344962"
            }
            RowLayout {
                Layout.fillWidth: true
                ClassicButton {
                    objectName: "palacePreviewSound"
                    Layout.fillWidth: true
                    text: "Preview"
                    enabled: sounds.available
                    onClicked: player.item.play(sounds.selection)
                }
                ClassicButton {
                    objectName: "palaceSendSound"
                    Layout.fillWidth: true
                    text: "Send to room"
                    enabled: sounds.app.roomUsable && !sendDelay.running
                    onClicked: {
                        sendDelay.start()
                        sounds.app.sendSpeech(")" + sounds.selection)
                    }
                    Timer { id: sendDelay; interval: 1400 }
                }
            }
        }
    }
}
