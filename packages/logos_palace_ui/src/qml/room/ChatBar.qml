import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: chatBar

    required property Item app

    objectName: "palaceInputStrip"
    Layout.fillWidth: true
    Layout.preferredHeight: width < 430 ? 54 : 62
    color: "#f7f8fc"
    property bool sending: false
    property int generation: 0
    property string notice: ""
    property var sent: []
    property int recallOffset: 0
    property string unfinished: ""
    readonly property string payload: {
        const value = chatInput.text.trim()
        // A typed prefix or face shortcut takes priority over the toolbox.
        if (/^[!:^].+/.test(value) || value.startsWith("/face ") || value.startsWith("/draw ")
                || /^\)(pop|boom|applause|crunch)( |$)/.test(value)
                || [";)", ")", "(", "|", ";", "["].includes(value))
            return value
        return app.balloonPrefix ? app.balloonPrefix + " " + value : value
    }
    readonly property int byteCount: utf8Size(payload)
    readonly property bool canSend: chatInput.enabled && !sending
        && chatInput.text.trim().length > 0 && byteCount > 0 && byteCount <= 280

    function utf8Size(value) {
        if (/[\x00-\x1f\x7f]/.test(value))
            return -1
        try {
            return encodeURIComponent(value).replace(/%[0-9A-F]{2}/g, "_").length
        } catch (error) {
            return -1
        }
    }

    function focusInput() {
        chatInput.forceActiveFocus()
    }

    function reset() {
        ++generation
        sending = false
        chatInput.clear()
        notice = ""
        sent = []
        recallOffset = 0
        unfinished = ""
    }

    function recall(delta) {
        if (recallOffset === 0)
            unfinished = chatInput.text
        recallOffset = Math.max(0, Math.min(sent.length, recallOffset + delta))
        chatInput.text = recallOffset ? sent[sent.length - recallOffset] : unfinished
        chatInput.cursorPosition = chatInput.length
        notice = ""
    }

    function submit() {
        if (!canSend)
            return
        const draft = chatInput.text
        const request = ++generation
        sending = true
        notice = ""
        app.sendSpeech(payload, function(receipt) {
            if (request !== generation)
                return
            sending = false
            if (!receipt.startsWith("ok;")) {
                notice = "Unconfirmed"
                return
            }
            sent = sent.concat([draft]).slice(-50)
            recallOffset = 0
            unfinished = ""
            if (chatInput.text === draft)
                chatInput.clear()
            if (receipt.indexOf("delivery=queued") >= 0)
                notice = "Queued locally"
        }, function() {
            if (request !== generation)
                return
            sending = false
            notice = "Not sent"
        })
        focusInput()
    }

    Rectangle {
        id: composerFrame
        anchors.fill: parent
        anchors.leftMargin: chatBar.width < 430 ? 7 : 12
        anchors.rightMargin: anchors.leftMargin
        anchors.topMargin: chatBar.width < 430 ? 5 : 8
        anchors.bottomMargin: anchors.topMargin
        radius: 12
        color: "white"
        border.color: chatInput.activeFocus ? "#8176de" : "#dfe2ee"
    }

    RowLayout {
        anchors.fill: composerFrame
        anchors.leftMargin: chatBar.width < 430 ? 9 : 14
        anchors.rightMargin: 5
        spacing: chatBar.width < 430 ? 6 : 10

        Text {
            text: "Public"
            color: "#5646d9"
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 18
            color: "#dfe2ee"
        }
        TextField {
            id: chatInput
            objectName: "palaceChatInput"
            Accessible.name: "Chat message"
            Layout.fillWidth: true
            Layout.minimumWidth: 24
            Layout.preferredHeight: 36
            leftPadding: 0
            rightPadding: 0
            placeholderText: "Message the room…"
            font.pixelSize: 14
            color: "#20243b"
            placeholderTextColor: "#626980"
            background: null
            selectedTextColor: "white"
            selectionColor: "#5646d9"
            enabled: chatBar.app.roomUsable && !chatBar.app.whisperOpen
                && !chatBar.app.communityRoomPending
            onTextEdited: {
                chatBar.notice = ""
                chatBar.recallOffset = 0
            }
            Keys.onUpPressed: chatBar.recall(1)
            Keys.onDownPressed: chatBar.recall(-1)
            // The text editor otherwise consumes the Palace Sounds shortcut
            // as Redo, even when the field has no edits to redo.
            Keys.onPressed: function(event) {
                if (chatBar.app.roomShortcutsEnabled && event.key === Qt.Key_Y
                        && event.modifiers === Qt.ControlModifier && !canRedo) {
                    chatBar.app.soundsOpen = !chatBar.app.soundsOpen
                    event.accepted = true
                }
            }
            Keys.onEscapePressed: {
                if (!chatBar.app.closeActiveUtilityPanel()) {
                    clear()
                    chatBar.recallOffset = 0
                    chatBar.notice = ""
                }
            }
            onAccepted: chatBar.submit()
            Keys.onTabPressed: function(event) {
                chatBar.app.focusScene()
                event.accepted = true
            }
        }
        Text {
            objectName: "palaceChatHint"
            text: chatBar.byteCount < 0 ? "Invalid text"
                : chatBar.sending ? "Sending…"
                : chatBar.notice || (chatBar.byteCount > 240 ? chatBar.byteCount + "/280 B" : "")
            visible: text.length > 0
            color: chatBar.byteCount < 0 || chatBar.byteCount > 280
                || chatBar.notice === "Not sent" ? "#ae3449" : "#626980"
            font.pixelSize: 11
        }
        ClassicButton {
            objectName: "palaceSayButton"
            text: "Send"
            primary: true
            Accessible.name: "Send chat message"
            Layout.preferredHeight: 34
            Layout.preferredWidth: chatBar.width < 430 ? 52 : 72
            font.bold: true
            enabled: chatBar.canSend
            onClicked: chatBar.submit()
        }
    }
}
