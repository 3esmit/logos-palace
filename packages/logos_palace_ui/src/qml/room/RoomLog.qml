pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

Rectangle {
    id: log

    required property Item app
    readonly property string scope: app.roomScope
    property var observed: ({})
    property bool initialized: false
    readonly property int entryCount: messages.count
    signal newSpeech(string text, double createdAt)
    objectName: "palaceRoomLog"
    width: Math.max(0, Math.min(350, parent.width - 16))
    height: Math.max(0, Math.min(326, parent.height - 16))
    visible: app.logOpen
    z: 12
    color: "#f7f8fc"
    radius: 12
    border.color: "#dfe2ee"
    clip: true

    ListModel { id: messages }

    // Only consume events observed in Core's transient projection. The log
    // stays in this window, never in settings, Storage or a public ledger.
    function collect() {
        if (!initialized || !scope)
            return
        const pending = []
        const current = {}
        for (const person of app.participants) {
            const latest = person.speech ? [{id: person.speechId || person.speech,
                                            text: person.speech, order: 0}] : []
            const events = person.recentSpeech && person.recentSpeech.length
                ? person.recentSpeech : latest
            for (const entry of events) {
                const key = person.userId + "/" + entry.id
                current[key] = true
                if (!observed[key] && !app.mutedUserIds.includes(person.userId))
                    pending.push({speaker: String(person.displayName || person.userId),
                                  body: entry.text, order: entry.order,
                                  createdAt: Number(entry.createdAt) || 0})
            }
        }
        observed = current
        if (!pending.length)
            return
        const follow = list.atYEnd
        pending.sort((a, b) => a.order - b.order)
        for (const entry of pending.slice(-100)) {
            messages.append(entry)
            newSpeech(entry.body, entry.createdAt)
        }
        if (messages.count > 100)
            messages.remove(0, messages.count - 100)
        if (follow)
            Qt.callLater(list.positionViewAtEnd)
    }
    Component.onCompleted: {
        initialized = true
        collect()
    }
    onScopeChanged: {
        messages.clear()
        observed = {}
        Qt.callLater(collect)
    }
    Connections {
        target: log.app
        function onParticipantsChanged() { Qt.callLater(log.collect) }
    }
    onVisibleChanged: if (visible) Qt.callLater(list.positionViewAtEnd)

    MouseArea { anchors.fill: parent }
    Rectangle {
        id: title
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
        color: "transparent"
        height: 34
        Text {
            anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
            width: Math.max(0, parent.width - 52)
            elide: Text.ElideRight
            text: "Room log  ·  " + log.app.displayRoomTitle
            textFormat: Text.PlainText
            color: "#20243b"
            font.bold: true
            font.pixelSize: 14
        }
        ClassicButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            quiet: true
            text: "×"
            height: 25
            hint: "Close log"
            onClicked: log.app.logOpen = false
        }
    }
    ListView {
        id: list
        objectName: "palaceLogEntries"
        anchors { left: parent.left; right: parent.right; top: title.bottom; bottom: clear.top; margins: 6 }
        model: messages
        clip: true
        spacing: 5
        ScrollBar.vertical: ScrollBar {}
        delegate: Text {
            required property string speaker
            required property string body
            text: speaker + "   " + body
            width: list.width - 12
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            color: "#13253c"
            font.pixelSize: 13
        }
        Text {
            visible: messages.count === 0
            width: list.width
            text: "Public messages from this room will appear here."
            wrapMode: Text.Wrap
            color: "#465974"
            font.pixelSize: 12
        }
    }
    Text {
        anchors { left: parent.left; leftMargin: 6; verticalCenter: clear.verticalCenter }
        text: "On this device until you leave"
        color: "#465974"
        font.pixelSize: 11
    }
    ClassicButton {
        id: clear
        objectName: "palaceClearLog"
        anchors { right: parent.right; bottom: parent.bottom; margins: 5 }
        text: "Clear"
        onClicked: messages.clear()
    }
}
