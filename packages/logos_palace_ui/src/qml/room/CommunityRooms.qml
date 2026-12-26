pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Column {
    id: community

    required property Item app
    required property Flickable viewport
    readonly property bool available: typeof app.createCommunityRoom === "function"
    readonly property bool joined: !!app.communityRoomId
    readonly property bool busy: app.communityRoomPending === true
    readonly property var rooms: app.communityRooms || []
    readonly property string invitation: String(app.communityInvite || "")
    property bool enterByCode: false
    property bool showShare: false
    property bool copied: false
    readonly property string scope: String(app.palaceId || "") + "/"
        + app.roomTitle + "/" + app.localUserId

    onScopeChanged: {
        enterByCode = false
        showShare = false
        copied = false
        codeEntry.clear()
    }
    onInvitationChanged: {
        copied = false
        if (!invitation)
            showShare = false
    }
    readonly property var themes: [
        {label: "Classic", value: "classic", tint: "#c5b797"},
        {label: "Dusk", value: "dusk", tint: "#c88b79"},
        {label: "Ocean", value: "ocean", tint: "#7eabcb"},
        {label: "Forest", value: "forest", tint: "#80aa8d"},
        {label: "Plum", value: "plum", tint: "#ab88b5"}
    ]
    objectName: "palaceCommunityRooms"
    visible: available
    spacing: 6

    function reveal(control) {
        const top = control.mapToItem(viewport.contentItem, 0, 0).y
        if (top < viewport.contentY)
            viewport.contentY = top
        else if (top + control.height > viewport.contentY + viewport.height)
            viewport.contentY = top + control.height - viewport.height
    }

    function create() {
        if (createButton.enabled)
            app.createCommunityRoom(roomName.text.trim(), theme.currentValue)
    }

    function codeValid(value) {
        const code = value.trim()
        return code.length > 12 && code.length <= 900 && code.startsWith("palace-room:")
            && !/[\x00-\x20\x7f-\x9f]/.test(code)
    }

    function shortId(value) {
        const id = String(value || "")
        return id.length > 12 ? id.slice(0, 8) + "…" + id.slice(-3) : id
    }

    component Caption: Text {
        width: community.width
        color: "#626980"
        font.pixelSize: 12
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
    }

    component Action: ClassicButton {
        id: action
        onActiveFocusChanged: if (activeFocus) community.reveal(action)
    }

    Rectangle { width: parent.width; height: 1; color: "#dfe2ee" }

    Caption {
        font.weight: Font.DemiBold
        font.pixelSize: 14
        color: "#20243b"
        text: "Community rooms in " + community.app.roomTitle
    }

    Caption {
        objectName: "palaceCommunityCurrent"
        visible: community.joined
        color: "#5646d9"
        font.weight: Font.DemiBold
        text: "Current room: " + String(community.app.communityRoomName || "")
    }

    Action {
        objectName: "palaceCommunityLeave"
        width: parent.width
        visible: community.joined
        enabled: visible && !community.busy
        text: "Return to " + community.app.roomTitle
        onClicked: community.app.leaveCommunityRoom()
    }

    Caption {
        text: "Public rooms. Anyone in " + community.app.roomTitle + " can discover them."
    }
    TextField {
        id: roomName
        objectName: "palaceCommunityName"
        width: parent.width
        height: 30
        font.pixelSize: 12
        color: "#20243b"
        placeholderTextColor: "#626980"
        background: Rectangle {
            radius: 8
            color: "#ffffff"
            border.color: roomName.activeFocus ? "#5646d9" : "#dfe2ee"
        }
        maximumLength: 72
        placeholderText: "Name your room"
        Accessible.name: "Community room name"
        enabled: community.app.roomUsable && !community.busy
        onActiveFocusChanged: if (activeFocus) community.reveal(roomName)
        onAccepted: community.create()
    }
    Caption {
        objectName: "palaceCommunityInvalidName"
        visible: community.available && roomName.text.length > 0
            && !community.app.communityRoomNameValid(roomName.text.trim())
        text: "Use 1–36 characters without control characters."
        color: "#922825"
    }

    RowLayout {
        width: parent.width
        spacing: 4
        Rectangle {
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            color: community.themes[Math.max(0, theme.currentIndex)].tint
            border.color: "#dfe2ee"
            radius: 6
        }
        ComboBox {
            id: theme
            objectName: "palaceCommunityTheme"
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            model: community.themes
            textRole: "label"
            valueRole: "value"
            font.pixelSize: 12
            leftPadding: 10
            background: Rectangle {
                radius: 8
                color: "#ffffff"
                border.color: theme.visualFocus ? "#5646d9" : "#dfe2ee"
            }
            contentItem: Text {
                text: theme.displayText
                color: "#20243b"
                font: theme.font
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            Accessible.name: "Room theme"
            enabled: community.app.roomUsable && !community.busy
            onActiveFocusChanged: if (activeFocus) community.reveal(theme)
        }
        Action {
            id: createButton
            objectName: "palaceCommunityCreate"
            primary: true
            Layout.preferredWidth: 90
            text: "Create room"
            enabled: community.available && community.app.roomUsable && !community.busy
                && community.app.communityRoomNameValid(roomName.text.trim())
            onClicked: community.create()
        }
    }

    RowLayout {
        width: parent.width
        spacing: 4
        Action {
            objectName: "palaceCommunityInviteToggle"
            Layout.fillWidth: true
            text: community.enterByCode ? "Hide room code entry" : "Enter room code"
            onClicked: {
                community.enterByCode = !community.enterByCode
                if (community.enterByCode)
                    Qt.callLater(codeEntry.forceActiveFocus)
            }
        }
        Action {
            objectName: "palaceCommunityShareToggle"
            Layout.fillWidth: true
            visible: community.joined && community.invitation.length > 0
            text: community.showShare ? "Hide share code" : "Share room"
            onClicked: {
                community.showShare = !community.showShare
                if (community.showShare)
                    Qt.callLater(copyCode.forceActiveFocus)
            }
        }
    }

    RowLayout {
        width: parent.width
        visible: community.enterByCode
        spacing: 4
        TextField {
            id: codeEntry
            objectName: "palaceCommunityInviteInput"
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            maximumLength: 901
            font.pixelSize: 12
            color: "#20243b"
            placeholderTextColor: "#626980"
            background: Rectangle {
                radius: 8
                color: "#ffffff"
                border.color: codeEntry.activeFocus ? "#5646d9" : "#dfe2ee"
            }
            placeholderText: "palace-room:…"
            Accessible.name: "Community room invite code"
            enabled: community.app.roomUsable && !community.busy
            onActiveFocusChanged: if (activeFocus) community.reveal(codeEntry)
            onAccepted: if (openCode.enabled) openCode.clicked()
        }
        Action {
            id: openCode
            objectName: "palaceCommunityInviteEnter"
            primary: true
            text: "Enter"
            enabled: codeEntry.enabled && community.codeValid(codeEntry.text)
            onClicked: community.app.enterCommunityRoom(codeEntry.text.trim())
        }
    }

    Caption {
        objectName: "palaceCommunityInvalidInvite"
        visible: community.enterByCode && codeEntry.text.length > 0
            && !community.codeValid(codeEntry.text)
        text: "Enter a complete palace-room: code."
        color: "#922825"
    }

    RowLayout {
        width: parent.width
        visible: community.showShare && community.joined && community.invitation.length > 0
        spacing: 4
        TextField {
            id: inviteText
            objectName: "palaceCommunityInviteCode"
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            readOnly: true
            selectByMouse: true
            font.pixelSize: 12
            color: "#20243b"
            placeholderTextColor: "#626980"
            background: Rectangle {
                radius: 8
                color: "#ffffff"
                border.color: inviteText.activeFocus ? "#5646d9" : "#dfe2ee"
            }
            text: community.invitation
            Accessible.name: "Shareable community room code"
            onActiveFocusChanged: if (activeFocus) community.reveal(inviteText)
        }
        Action {
            id: copyCode
            objectName: "palaceCommunityCopyInvite"
            text: community.copied ? "Copied" : "Copy code"
            onClicked: {
                inviteText.selectAll()
                inviteText.copy()
                community.copied = true
            }
        }
    }

    Caption {
        objectName: "palaceCommunityStatus"
        visible: text.length > 0
        text: community.busy ? "Room request pending…"
            : String(community.app.communityRoomError || "")
    }

    Caption {
        visible: community.rooms.length === 0
        text: "No community rooms discovered or saved here yet."
    }

    // Presence updates replace the snapshot, even while a mouse press is in
    // progress. Keep each button attached to the same signed room ID.
    ListModel { id: directory }
    function updateDirectory() {
        for (let i = 0; i < rooms.length; ++i) {
            const id = rooms[i].id
            let j = i
            while (j < directory.count && directory.get(j).roomId !== id)
                ++j
            if (j === directory.count)
                directory.insert(i, {roomId: id})
            else if (j !== i)
                directory.move(j, i, 1)
        }
        if (directory.count > rooms.length)
            directory.remove(rooms.length, directory.count - rooms.length)
    }
    Component.onCompleted: updateDirectory()
    onRoomsChanged: updateDirectory()

    Repeater {
        model: directory
        delegate: Rectangle {
            id: entry
            required property string roomId
            readonly property var modelData: community.rooms.find(room => room.id === roomId)
                || ({id: roomId, unavailable: true})
            readonly property bool current: modelData.id === community.app.communityRoomId
            width: community.width
            height: entryContents.implicitHeight + 12
            radius: 9
            color: entry.current ? "#eeecff" : "#ffffff"
            border.color: entry.current ? "#d9d4ff" : "#dfe2ee"

            RowLayout {
                id: entryContents
                anchors.fill: parent
                anchors.margins: 6
                spacing: 5

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: entry.modelData.unavailable ? "Unavailable bookmark" : entry.modelData.name
                        font.pixelSize: 12
                        font.bold: entry.current
                        color: "#20243b"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: entry.modelData.unavailable ? community.shortId(entry.modelData.id)
                            : entry.modelData.count + " here · "
                                + (entry.modelData.ownerId === community.app.localUserId
                                    ? "Yours" : community.shortId(entry.modelData.ownerId))
                                + (entry.current ? " · Current" : entry.modelData.saved ? " · Saved" : "")
                        font.pixelSize: 11
                        color: "#626980"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                    }
                }
                Action {
                    objectName: "palaceCommunityEnter-" + entry.modelData.id
                    visible: !entry.current && !entry.modelData.unavailable
                    text: "Enter"
                    hint: !visible ? "" : "Enter " + entry.modelData.name
                        + " · Owner " + community.shortId(entry.modelData.ownerId)
                        + " · Room " + community.shortId(entry.modelData.id)
                    enabled: visible && community.app.roomUsable && !entry.current && !community.busy
                    onClicked: community.app.enterCommunityRoom(entry.modelData.id)
                }
                Action {
                    objectName: "palaceCommunityForget-" + entry.modelData.id
                    visible: !entry.current && entry.modelData.saved === true
                    text: "Forget"
                    hint: "Forget saved room " + (entry.modelData.name || community.shortId(entry.modelData.id))
                    enabled: visible && community.app.roomUsable && !entry.current && !community.busy
                    onClicked: community.app.forgetCommunityRoom(entry.modelData.id)
                }
            }
        }
    }
}
