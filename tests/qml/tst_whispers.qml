import QtQuick
import QtTest
import "../../packages/logos_palace_ui/src/qml/room" as Room

Item {
    width: 440
    height: 360

    Item {
        id: app
        property bool whisperOpen: true
        property string whisperPeerId
        property bool roomUsable: true
        property string roomScope: "home/atrium/alice"
        property string localUserId: "alice"
        property var privateMessages: []
        property var participants: []
        property var onSuccess
        property var onFailure
        property string sentTo
        property string sentText
        property bool startSend: true

        function openWhisper(id) { whisperPeerId = id }
        function whisper(userId, text, accepted, rejected) {
            sentTo = userId
            sentText = text
            onSuccess = accepted
            onFailure = rejected
            return startSend
        }
    }

    Room.Whispers {
        id: panel
        anchors.centerIn: parent
        app: app
    }

    TestCase {
        name: "Whispers"
        when: windowShown

        function item(name) {
            const control = findChild(panel, "palaceWhisper" + name)
            verify(control !== null, name)
            return control
        }

        function message(sender, recipient, text) {
            return {id: sender + "-" + recipient, senderId: sender,
                    recipientId: recipient, text: text, createdAt: 4000}
        }

        function init() {
            app.roomScope = "home/atrium/alice"
            app.whisperPeerId = ""
            app.whisperOpen = true
            app.startSend = true
            app.sentTo = ""
            app.sentText = ""
            app.participants = [{userId: "alice", displayName: "Alice"},
                                {userId: "bob", displayName: "Bob"}]
            app.privateMessages = []
        }

        function test_recipient_selection_and_private_history() {
            const picker = item("Recipient")
            app.privateMessages = [message("bob", "alice", "<b>plain</b>"),
                                   message("alice", "carol", "old thread"),
                                   message("bob", "zara", "not mine")]
            compare(picker.count, 2)
            compare(picker.currentIndex, -1)
            verify(!item("Input").enabled)
            mouseClick(picker)
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Return)
            tryCompare(app, "whisperPeerId", "bob")
            const history = item("History")
            tryCompare(history, "count", 1)
            tryVerify(() => history.itemAtIndex(0) !== null)
            compare(history.itemAtIndex(0).text, "Bob  ·  <b>plain</b>")
            compare(history.itemAtIndex(0).textFormat, Text.PlainText)
            mouseClick(picker)
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Return)
            tryCompare(app, "whisperPeerId", "carol")
            compare(history.count, 1)
            tryVerify(() => history.itemAtIndex(0) !== null)
            tryCompare(history.itemAtIndex(0), "text", "You  ·  old thread")
            verify(!item("Input").enabled)
            verify(!item("Send").enabled)
        }

        function test_recipient_identity_and_history_scroll_stay_stable() {
            app.participants = [{userId: "bob", displayName: "Same"},
                                {userId: "carol", displayName: "Same"}]
            const picker = item("Recipient")
            compare(picker.textAt(0), "Same  ·  bob")
            compare(picker.textAt(1), "Same  ·  carol")
            const model = picker.model
            app.participants = [{userId: "bob", displayName: "Same", x: 12},
                                {userId: "carol", displayName: "Same", x: 30}]
            verify(picker.model === model)
            verify(item("Privacy").text.includes("recipient IDs"))
            app.whisperPeerId = "bob"
            const history = item("History")
            const entries = []
            for (let index = 0; index < 32; ++index) {
                const entry = message("bob", "alice", "Message " + index)
                entry.id = String(index)
                entries.push(entry)
            }
            app.privateMessages = entries.slice()
            tryCompare(history, "count", 32)
            history.positionViewAtIndex(5, ListView.Beginning)
            verify(!history.atYEnd)
            const previousY = history.contentY
            entries.push(message("bob", "alice", "A new message"))
            app.privateMessages = entries
            tryCompare(history, "count", 33)
            verify(!history.atYEnd)
            verify(Math.abs(history.contentY - previousY) < 2)
        }

        function test_validation_and_async_receipts() {
            app.whisperPeerId = "bob"
            const input = item("Input")
            const send = item("Send")
            input.text = "á".repeat(141)
            verify(!send.enabled)
            input.text = "one\u007ftwo"
            verify(!send.enabled)
            input.text = "🙂".repeat(70)
            verify(send.enabled)
            mouseClick(send)
            compare(app.sentTo, "bob")
            compare(app.sentText, "🙂".repeat(70))
            verify(!send.enabled)
            app.onFailure("Delivery unavailable")
            compare(input.text, app.sentText)
            compare(item("Status").text, "Delivery unavailable")
            mouseClick(send)
            input.text = "next draft"
            app.onSuccess()
            compare(input.text, "next draft")
            input.forceActiveFocus()
            keyClick(Qt.Key_Return)
            compare(app.sentText, "next draft")
            app.onSuccess()
            compare(input.text, "")
            app.startSend = false
            input.text = "keep this"
            mouseClick(send)
            compare(input.text, "keep this")
            compare(item("Status").text, "Whisper could not be sent.")
        }

        function test_scope_and_peer_discard_drafts_and_late_receipts() {
            const input = item("Input")
            app.participants = [{userId: "bob", displayName: "Bob"},
                                {userId: "carol", displayName: "Carol"}]
            app.whisperPeerId = "bob"
            input.text = "for Bob"
            mouseClick(item("Send"))
            const oldSuccess = app.onSuccess
            const oldFailure = app.onFailure
            app.whisperPeerId = "carol"
            compare(input.text, "")
            input.text = "for Carol"
            oldFailure("old failure")
            oldSuccess()
            compare(input.text, "for Carol")
            compare(item("Status").text, "")
            app.roomScope = "home/lounge/alice"
            compare(input.text, "")
            input.text = "do not retain"
            mouseClick(item("Close"))
            compare(input.text, "")
            verify(!panel.visible)
        }
    }
}
