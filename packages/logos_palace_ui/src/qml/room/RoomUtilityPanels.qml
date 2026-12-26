pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

Item {
    id: utility

    required property Item app

    readonly property int panelInset: 8
    readonly property int titleHeight: 36
    readonly property bool inCommunityRoom: !!app.communityRoomId
    readonly property bool canManagePeople: app.canBanUser || app.canDelegateModerator
    readonly property bool showModerationStatus: canManagePeople
        || (app.canBanProp && app.availablePropId.length > 0)
        || (app.canSetRoomLock && !inCommunityRoom)
    readonly property string selectedUserId: app.selectedModerationUserId
    readonly property bool hasOtherUserSelected: app.localUserId.length === 64
        && selectedUserId.length === 64 && selectedUserId !== app.localUserId
        && app.selectedModerationUser() !== null
    readonly property string propHandle: app.activePropAsset.available === true
        && /^[0-9a-f]{64}$/.test(String(app.activePropAsset.handle || ""))
        ? String(app.activePropAsset.handle) : ""
    readonly property bool hasProp: propHandle.length > 0 && app.availablePropId.length > 0
    readonly property bool propWorn: hasProp && app.localWornPropId === app.availablePropId

    enabled: app.roomUsable
        && (app.roomListOpen || app.userListOpen || app.propBagOpen)
    visible: enabled
    z: 10

    function revealControl(control, viewport) {
        var top = control.mapToItem(viewport.contentItem, 0, 0).y
        var bottom = top + control.height
        if (top < viewport.contentY)
            viewport.contentY = top
        else if (bottom > viewport.contentY + viewport.height)
            viewport.contentY = bottom - viewport.height
    }

    component UtilityWindow: Rectangle {
        id: panel

        default property alias contents: body.data
        required property string title
        required property int preferredWidth
        required property real bodyHeight
        signal closeRequested()

        width: Math.max(0, Math.min(preferredWidth, utility.width - 2 * utility.panelInset))
        height: Math.max(0, Math.min(utility.titleHeight + bodyHeight + 22,
                                     utility.height - 2 * utility.panelInset))
        clip: true
        radius: 14
        color: "#f7f8fc"
        border.color: "#dfe2ee"

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Rectangle {
            id: titleStrip
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 2
            height: utility.titleHeight
            color: "transparent"

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 11
                anchors.right: closeButton.left
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                text: panel.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: "#20243b"
                font.bold: true
                font.pixelSize: 15
            }

            UtilityButton {
                id: closeButton
                anchors.right: parent.right
                anchors.rightMargin: 2
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28
                quiet: true
                text: "×"
                Accessible.name: "Close " + panel.title.toLowerCase()
                onClicked: panel.closeRequested()
            }
        }

        Item {
            id: body
            anchors.top: titleStrip.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 10
        }
    }

    component PanelScroll: Flickable {
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        contentWidth: width
        ScrollBar.vertical: ScrollBar {}
    }

    component UtilityButton: ClassicButton {
        id: button

        property Flickable viewport: null

        height: 28
        font.pixelSize: 12
        Accessible.name: text
        onActiveFocusChanged: {
            if (activeFocus && viewport)
                utility.revealControl(button, viewport)
        }
    }

    UtilityWindow {
        objectName: "palaceRoomListPanel"
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: utility.panelInset
        title: "Rooms"
        preferredWidth: 350
        bodyHeight: Math.min(480, roomOptions.implicitHeight)
        visible: utility.app.roomListOpen
        onCloseRequested: utility.app.roomListOpen = false

        PanelScroll {
            id: roomScroll
            contentHeight: roomOptions.implicitHeight

            Column {
                id: roomOptions
                width: Math.max(0, roomScroll.width - (roomScroll.contentHeight > roomScroll.height ? 12 : 0))
                spacing: 4

                UtilityButton {
                    objectName: "palaceRoomListAtrium"
                    width: roomOptions.width
                    viewport: roomScroll
                    text: !utility.inCommunityRoom && utility.app.roomTitle === "Atrium" ? "Atrium (current)" : "Atrium"
                    enabled: utility.app.ready
                    onClicked: {
                        utility.app.selectFixedRoom("atrium")
                        utility.app.roomListOpen = false
                    }
                }

                UtilityButton {
                    objectName: "palaceRoomListLounge"
                    width: roomOptions.width
                    viewport: roomScroll
                    text: !utility.inCommunityRoom && utility.app.roomTitle === "Lounge" ? "Lounge (current)" : "Lounge"
                    enabled: utility.app.ready
                        && (utility.app.roomTitle !== "Atrium" || !utility.app.doorBlocked)
                    onClicked: {
                        utility.app.selectFixedRoom("lounge")
                        utility.app.roomListOpen = false
                    }
                }

                CommunityRooms {
                    width: roomOptions.width
                    app: utility.app
                    viewport: roomScroll
                }
            }
        }
    }

    UtilityWindow {
        objectName: "palacePropBagPanel"
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: utility.panelInset
        title: "Prop bag"
        preferredWidth: 208
        bodyHeight: propContents.implicitHeight
        visible: utility.app.propBagOpen
        onCloseRequested: utility.app.propBagOpen = false

        PanelScroll {
            id: propScroll
            contentHeight: propContents.implicitHeight

            Column {
                id: propContents
                width: Math.max(0, propScroll.width - (propScroll.contentHeight > propScroll.height ? 12 : 0))
                spacing: 6

                UtilityButton {
                    objectName: "palaceEditAvatar"
                    width: propContents.width
                    viewport: propScroll
                    visible: utility.app.avatarEditorOpen !== undefined
                    text: "Edit avatar"
                    enabled: utility.app.ready
                    onClicked: {
                        utility.app.propBagOpen = false
                        utility.app.avatarEditorOpen = true
                    }
                }

                Text {
                    width: propContents.width
                    visible: !utility.hasProp
                    text: "No prop is available in this room yet."
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: "#565e78"
                    font.pixelSize: 12
                }

                Rectangle {
                    id: preview
                    width: propContents.width
                    height: 86
                    visible: utility.hasProp
                    color: "#f9fbfe"
                    border.color: "#dfe2ee"

                    Image {
                        id: propImage
                        objectName: "palacePropBagPreview"
                        anchors.fill: parent
                        anchors.margins: 6
                        source: utility.hasProp ? "image://basecamp-verified/" + utility.propHandle : ""
                        fillMode: Image.PreserveAspectFit
                        smooth: false
                    }

                    Text {
                        anchors.fill: parent
                        anchors.margins: 6
                        visible: propImage.status === Image.Loading || propImage.status === Image.Error
                        text: propImage.status === Image.Error ? "Preview unavailable" : "Loading preview…"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        wrapMode: Text.Wrap
                        color: "#565e78"
                        font.pixelSize: 12
                    }

                    TapHandler {
                        enabled: utility.app.ready && utility.hasProp
                        onDoubleTapped: {
                            if (utility.propWorn)
                                utility.app.removeProp(utility.app.availablePropId)
                            else
                                utility.app.wearProp(utility.app.availablePropId)
                        }
                    }

                    ToolTip.visible: previewHover.hovered && utility.app.ready
                    ToolTip.text: utility.propWorn ? "Double-click to remove" : "Double-click to wear"
                    HoverHandler {
                        id: previewHover
                        cursorShape: utility.app.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }

                Text {
                    width: propContents.width
                    visible: utility.hasProp
                    text: utility.app.availablePropId
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: "#20243b"
                    font.bold: true
                    font.pixelSize: 12
                }

                Text {
                    width: propContents.width
                    visible: utility.hasProp
                    text: utility.propWorn ? "Worn" : "Ready to wear"
                    color: "#565e78"
                    font.pixelSize: 12
                }

                Row {
                    width: propContents.width
                    spacing: 6
                    visible: utility.hasProp

                    UtilityButton {
                        width: Math.max(0, (propContents.width - 6) / 2)
                        viewport: propScroll
                        text: "Wear"
                        enabled: utility.app.ready && utility.hasProp && !utility.propWorn
                        onClicked: utility.app.wearProp(utility.app.availablePropId)
                    }

                    UtilityButton {
                        width: Math.max(0, (propContents.width - 6) / 2)
                        viewport: propScroll
                        text: "Remove"
                        enabled: utility.app.ready && utility.propWorn
                        onClicked: utility.app.removeProp(utility.app.availablePropId)
                    }
                }
            }
        }
    }

    UtilityWindow {
        objectName: "palaceModerationPanel"
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: utility.panelInset
        title: "People"
        preferredWidth: 224
        bodyHeight: Math.min(318, moderationRosterContent.implicitHeight)
        visible: utility.app.userListOpen
        onCloseRequested: utility.app.userListOpen = false

        PanelScroll {
            id: moderationScroll
            objectName: "palaceModerationRoster"
            contentHeight: moderationRosterContent.implicitHeight

            Column {
                id: moderationRosterContent
                width: Math.max(0, moderationScroll.width
                                - (moderationScroll.contentHeight > moderationScroll.height ? 12 : 0))
                spacing: 4

                Repeater {
                    model: utility.app.participants.length

                    delegate: Button {
                        id: rosterUser

                        objectName: "palaceModerationRosterUser"
                        required property int index
                        readonly property var participant: utility.app.participants[index] || ({})
                        readonly property string participantName:
                            String(participant.displayName || participant.userId || "Unknown")
                        readonly property string participantUserId: String(participant.userId || "")
                        readonly property bool isSelf: participantUserId.length > 0
                            && participantUserId === utility.app.localUserId
                        width: moderationRosterContent.width
                        height: 26
                        text: isSelf ? "(You) " + participantName
                            : (utility.app.mutedUserIds.includes(participantUserId)
                               ? "(Muted) " : "") + participantName
                        font.pixelSize: 12
                        checkable: true
                        autoExclusive: true
                        checked: utility.app.selectedModerationUserId === participantUserId
                        enabled: participantUserId.length > 0
                        Accessible.name: "Select " + participantName + (isSelf ? " (you)" : "")
                        onClicked: utility.app.selectedModerationUserId = participantUserId
                        onActiveFocusChanged: {
                            if (activeFocus)
                                utility.revealControl(rosterUser, moderationScroll)
                        }

                        contentItem: Text {
                            text: rosterUser.text
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: "#20243b"
                            font: rosterUser.font
                            verticalAlignment: Text.AlignVCenter
                        }

                        background: Rectangle {
                            color: rosterUser.checked ? "#e8e5ff" : (rosterUser.hovered ? "#fafcff" : "#ffffff")
                            border.color: rosterUser.activeFocus || rosterUser.checked ? "#5646d9" : "#dfe2ee"
                        }
                    }
                }

                Text {
                    width: moderationRosterContent.width
                    visible: utility.app.participants.length === 0
                    text: "Nobody is here yet."
                    wrapMode: Text.Wrap
                    color: "#565e78"
                    font.pixelSize: 12
                }

                UtilityButton {
                    objectName: "palaceMuteUser"
                    width: moderationRosterContent.width
                    viewport: moderationScroll
                    visible: utility.hasOtherUserSelected
                    text: utility.app.mutedUserIds.includes(utility.selectedUserId)
                        ? "Unmute on this device" : "Mute on this device"
                    onClicked: utility.app.toggleLocalMute(utility.selectedUserId)
                }

                UtilityButton {
                    objectName: "palaceWhisperUser"
                    width: moderationRosterContent.width
                    viewport: moderationScroll
                    visible: utility.hasOtherUserSelected
                        && typeof utility.app.openWhisper === "function"
                    text: "Whisper"
                    onClicked: utility.app.openWhisper(utility.selectedUserId)
                }

                Rectangle {
                    objectName: "palaceModerationUserFooter"
                    width: moderationRosterContent.width
                    height: userActions.implicitHeight + 8
                    visible: utility.canManagePeople
                    color: "#eeecff"
                    border.color: "#dfe2ee"

                    Column {
                        id: userActions
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 4
                        spacing: 4

                        Text {
                            width: userActions.width
                            text: utility.hasOtherUserSelected
                                ? utility.app.selectedModerationUserName()
                                : "Select another person to moderate."
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: "#565e78"
                            font.pixelSize: 12
                        }

                        UtilityButton {
                            objectName: "palaceBanUserButton"
                            property string subjectUserId: utility.app.selectedModerationUserId
                            width: userActions.width
                            viewport: moderationScroll
                            text: "Ban selected user"
                            visible: utility.app.canBanUser
                            enabled: utility.app.canBanUser && utility.hasOtherUserSelected
                            onClicked: utility.app.banUser(subjectUserId)
                        }

                        UtilityButton {
                            objectName: "palaceDelegateModeratorButton"
                            property string subjectUserId: utility.app.selectedModerationUserId
                            width: userActions.width
                            viewport: moderationScroll
                            text: "Make moderator"
                            visible: utility.app.canDelegateModerator
                            enabled: utility.app.canDelegateModerator && utility.hasOtherUserSelected
                            ToolTip.visible: hovered
                            ToolTip.text: "Grant moderation and room-lock capability"
                            onClicked: utility.app.delegateModerator(subjectUserId)
                        }
                    }
                }

                UtilityButton {
                    objectName: "palaceBanAssignedPropButton"
                    width: moderationRosterContent.width
                    viewport: moderationScroll
                    text: "Ban assigned prop"
                    visible: utility.app.canBanProp && utility.app.availablePropId.length > 0
                    enabled: utility.app.canBanProp && utility.app.availablePropId.length > 0
                    onClicked: utility.app.banProp(utility.app.availablePropId)
                }

                UtilityButton {
                    objectName: "palaceRoomLockButton"
                    width: moderationRosterContent.width
                    viewport: moderationScroll
                    text: (utility.app.roomLocked ? "Unlock " : "Lock ") + utility.app.roomTitle
                    visible: utility.app.canSetRoomLock && !utility.inCommunityRoom
                    enabled: visible
                    onClicked: utility.app.setRoomLocked(utility.app.roomTitle, !utility.app.roomLocked)
                }

                Text {
                    objectName: "palaceModerationStatus"
                    width: moderationRosterContent.width
                    visible: utility.showModerationStatus
                    text: "Moderation: "
                        + (utility.app.encodedStatusValue(utility.app.moderationState, "state") || "idle")
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: "#565e78"
                    font.pixelSize: 12
                }
            }
        }
    }
}
