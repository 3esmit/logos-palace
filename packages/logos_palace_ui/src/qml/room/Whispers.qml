pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: whisper

    required property Item app
    readonly property string peerId: String(app.whisperPeerId || "")
    readonly property string scope: String(app.roomScope || "")
    readonly property var presentPeers: (app.participants || []).filter(person =>
        person && person.userId && person.userId !== app.localUserId
        && person.present !== false)
    readonly property var peer: presentPeers.find(person => person.userId === peerId)
    readonly property bool muted: (app.mutedUserIds || []).includes(peerId)
    // Movement and other presence updates can produce fresh participant
    // objects without changing the recipient choices.
    readonly property string threadKey: JSON.stringify(collectThreads())
    readonly property var threads: JSON.parse(threadKey)
    readonly property var conversation: (app.privateMessages || []).filter(message =>
        isMyMessage(message) && otherUser(message) === peerId)
    property var displayedMessages: []
    property bool followTail: true
    property var request: null
    property string feedback: ""

    objectName: "palaceWhisperPanel"
    visible: app.whisperOpen && app.roomUsable
    width: Math.max(0, Math.min(410, parent.width - 16))
    height: Math.max(0, Math.min(400, parent.height - 16))
    z: 16
    clip: true
    radius: 12
    color: "#f7f8fc"
    border.color: "#dfe2ee"

    function isMyMessage(message) {
        return app.localUserId && message && (message.senderId === app.localUserId
            || message.recipientId === app.localUserId)
    }

    function otherUser(message) {
        return message.senderId === app.localUserId ? message.recipientId : message.senderId
    }

    function shortId(userId) {
        return userId.length > 12 ? userId.slice(0, 8) + "…" + userId.slice(-3) : userId
    }

    function collectThreads() {
        const choices = presentPeers.map(person => ({
            key: person.userId,
            name: String(person.displayName || "Peer"),
            label: String(person.displayName || "Peer") + "  ·  " + shortId(person.userId)
        }))
        const departed = new Set()
        for (const message of app.privateMessages || []) {
            if (!isMyMessage(message))
                continue
            const other = otherUser(message)
            if (other && other !== app.localUserId
                    && !choices.some(choice => choice.key === other)
                    && !departed.has(other)) {
                departed.add(other)
                choices.push({key: other, name: "Away", label: "Away  ·  " + shortId(other)})
            }
        }
        if (peerId && peerId !== app.localUserId && !choices.some(choice => choice.key === peerId))
            choices.push({key: peerId, name: "Away", label: "Away  ·  " + shortId(peerId)})
        return choices
    }

    function draftAllowed(value) {
        if (!value.trim() || /[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]/.test(value))
            return false
        let bytes = 0
        for (let index = 0; index < value.length; ++index) {
            const code = value.charCodeAt(index)
            if (code >= 0xd800 && code <= 0xdbff) {
                const low = value.charCodeAt(++index)
                if (!(low >= 0xdc00 && low <= 0xdfff))
                    return false
                bytes += 4
            } else if (code >= 0xdc00 && code <= 0xdfff) {
                return false
            } else {
                bytes += code < 0x80 ? 1 : (code < 0x800 ? 2 : 3)
            }
        }
        return bytes <= 280
    }

    function resetDraft() {
        request = null
        feedback = ""
        composer.clear()
    }

    function sendDraft() {
        if (!sendButton.enabled)
            return
        const submitted = {text: composer.text}
        request = submitted
        feedback = ""
        const fail = function(reason) {
            if (request !== submitted)
                return
            request = null
            feedback = reason ? String(reason) : "Whisper could not be sent."
        }
        const started = app.whisper(peerId, submitted.text, function() {
            if (request !== submitted)
                return
            request = null
            if (composer.text === submitted.text)
                composer.clear()
        }, fail)
        if (!started)
            fail("")
    }

    function focusConversation() {
        if (visible) {
            if (peer)
                composer.forceActiveFocus()
            else
                recipient.forceActiveFocus()
        }
    }

    function syncHistory() {
        const previousY = history.contentY
        const atEnd = followTail || history.atYEnd
        displayedMessages = visible ? conversation : []
        history.forceLayout()
        if (atEnd)
            history.positionViewAtEnd()
        else
            history.contentY = Math.max(history.originY,
                Math.min(previousY, history.originY + history.contentHeight - history.height))
        followTail = false
    }

    function resetHistory() {
        displayedMessages = []
        followTail = true
        Qt.callLater(syncHistory)
    }

    onPeerIdChanged: {
        resetDraft()
        resetHistory()
        Qt.callLater(focusConversation)
    }
    onScopeChanged: {
        resetDraft()
        resetHistory()
    }
    onVisibleChanged: {
        resetHistory()
        if (visible)
            Qt.callLater(focusConversation)
        else
            resetDraft()
    }
    onConversationChanged: Qt.callLater(syncHistory)

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: whisper.width < 330 ? 9 : 14
        spacing: whisper.height < 300 ? 4 : 8

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            color: "transparent"
            Text {
                anchors { left: parent.left; leftMargin: 0; verticalCenter: parent.verticalCenter }
                text: "Private conversation"
                color: "#20243b"
                font.weight: Font.DemiBold
                font.pixelSize: 18
            }
            ClassicButton {
                objectName: "palaceWhisperClose"
                anchors.right: parent.right
                width: 32
                height: parent.height
                text: "×"
                hint: "Close private conversation"
                onClicked: whisper.app.whisperOpen = false
            }
        }

        ComboBox {
            id: recipient
            objectName: "palaceWhisperRecipient"
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            font.pixelSize: 13
            background: Rectangle {
                radius: 8
                color: "white"
                border.color: recipient.visualFocus ? "#5646d9" : "#dfe2ee"
            }
            model: whisper.threads
            textRole: "label"
            valueRole: "key"
            currentIndex: whisper.threads.findIndex(choice => choice.key === whisper.peerId)
            displayText: currentIndex < 0 ? "Choose a person in this room" : currentText
            Accessible.name: "Whisper recipient"
            enabled: whisper.threads.length > 0
            onActivated: whisper.app.openWhisper(currentValue)
            contentItem: Text {
                leftPadding: 10
                rightPadding: 28
                text: recipient.displayText
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                verticalAlignment: Text.AlignVCenter
                font: recipient.font
                color: "#20243b"
            }
            delegate: ItemDelegate {
                id: choice
                required property var modelData
                required property int index
                width: recipient.width
                highlighted: recipient.highlightedIndex === index
                text: modelData.label
                contentItem: Text {
                    text: choice.text
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    verticalAlignment: Text.AlignVCenter
                    font: recipient.font
                    color: "#20243b"
                }
            }
        }

        Text {
            objectName: "palaceWhisperPrivacy"
            Layout.fillWidth: true
            text: "Messages are encrypted end to end and kept here for up to 5 minutes. Peers can see sender and recipient IDs."
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: "#626980"
            font.pixelSize: 11
        }

        ListView {
            id: history
            objectName: "palaceWhisperHistory"
            Layout.fillHeight: true
            Layout.fillWidth: true
            clip: true
            spacing: 5
            model: whisper.displayedMessages
            ScrollBar.vertical: ScrollBar { }

            delegate: Item {
                id: entry
                required property var modelData
                readonly property bool sent: modelData.senderId === whisper.app.localUserId
                readonly property string text: author.text + "  ·  " + body.text
                readonly property int textFormat: body.textFormat
                Accessible.name: text
                Accessible.role: Accessible.StaticText
                width: Math.max(0, history.width - 9)
                implicitHeight: messageCard.height

                Rectangle {
                    id: messageCard
                    x: entry.sent ? entry.width - width : 0
                    width: Math.min(entry.width * 0.92, Math.max(author.implicitWidth, body.implicitWidth) + 22)
                    height: author.height + body.height + 15
                    radius: 10
                    color: entry.sent ? "#eeebff" : "white"
                    border.color: entry.sent ? "#e0dcff" : "#dfe2ee"
                    Text {
                        id: author
                        x: 11
                        y: 6
                        width: Math.max(0, parent.width - 22)
                        text: entry.sent ? "You" : String(whisper.peer ? whisper.peer.displayName || "Peer" : "Peer")
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: entry.sent ? "#5646d9" : "#626980"
                    }
                    Text {
                        id: body
                        x: author.x
                        y: author.y + author.height + 2
                        width: author.width
                        text: entry.modelData.text
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: "#20243b"
                        font.pixelSize: 13
                    }
                }
            }

            Text {
                width: parent.width
                visible: history.count === 0
                text: "No private messages in this conversation."
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: "#626980"
                font.pixelSize: 12
            }
        }

        Text {
            objectName: "palaceWhisperStatus"
            Layout.fillWidth: true
            visible: text.length > 0
            text: whisper.muted ? "Unmute this person in Users to exchange private messages."
                : whisper.request ? "Sending…"
                : composer.text.length && !whisper.draftAllowed(composer.text)
                    ? "Use 1–280 UTF-8 bytes without control characters."
                : whisper.feedback || (whisper.peerId && !whisper.peer
                                       ? "This person is no longer in the room." : "")
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: "#626980"
            font.pixelSize: 12
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 7
            TextField {
                id: composer
                objectName: "palaceWhisperInput"
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                Layout.minimumWidth: 24
                font.pixelSize: 13
                leftPadding: 10
                color: "#20243b"
                placeholderTextColor: "#626980"
                selectionColor: "#5646d9"
                background: Rectangle {
                    color: "white"
                    radius: 9
                    border.color: composer.activeFocus ? "#5646d9" : "#dfe2ee"
                }
                maximumLength: 280
                placeholderText: "Private message"
                Accessible.name: "Private message"
                enabled: !!whisper.peer && !whisper.muted && whisper.app.roomUsable
                onAccepted: whisper.sendDraft()
            }

            ClassicButton {
                id: sendButton
                objectName: "palaceWhisperSend"
                Layout.preferredWidth: 64
                Layout.preferredHeight: 36
                primary: true
                text: "Send"
                hint: "Send private message"
                enabled: composer.enabled && !whisper.request && whisper.draftAllowed(composer.text)
                onClicked: whisper.sendDraft()
            }
        }
    }
}
