import QtQuick
import QtTest
import "../../packages/logos_palace_ui/src/qml/room" as Room

Item {
    width: 780
    height: 640

    Item {
        id: app

        property bool ready: true
        property bool roomUsable: true
        property bool roomListOpen: true
        property bool propBagOpen: false
        property bool userListOpen: false
        property bool doorBlocked: false
        property bool roomLocked: false
        property bool avatarEditorOpen: false
        property bool canBanUser: false
        property bool canBanProp: false
        property bool canDelegateModerator: false
        property bool canSetRoomLock: true
        property string localUserId: "a".repeat(64)
        property string selectedModerationUserId: "b".repeat(64)
        property string roomTitle: "Atrium"
        property string communityRoomId
        property string communityRoomName
        property string communityInvite
        property string communityRoomError
        property bool communityRoomPending
        property var communityRooms: []
        property var activePropAsset: ({available: false})
        property string availablePropId
        property string localWornPropId
        property string moderationState
        property var participants: [{userId: selectedModerationUserId, displayName: "Bob"}]
        property var mutedUserIds: []
        property string requested
        property bool submit: true

        function communityRoomNameValid(name) {
            return name.length > 0 && name.replace(/[\ud800-\udbff][\udc00-\udfff]/g, "_").length <= 36 && !/[\x00-\x1f\x7f]/.test(name)
        }
        function createCommunityRoom(name, theme) {
            requested = "create:" + name + ":" + theme
            return submit
        }
        function enterCommunityRoom(id) { requested = "enter:" + id; return submit }
        function leaveCommunityRoom() { requested = "leave:" + roomTitle; return submit }
        function forgetCommunityRoom(id) { requested = "forget:" + id; return submit }
        function selectFixedRoom(room) { requested = "fixed:" + room }
        function selectedModerationUser() { return participants[0] }
        function selectedModerationUserName() { return participants[0].displayName }
        function openWhisper(user) { requested = "whisper:" + user }
        function encodedStatusValue(state, key) { return "" }
    }

    Room.RoomUtilityPanels {
        id: utility
        anchors.fill: parent
        app: app
    }

    TestCase {
        name: "CommunityRooms"
        when: windowShown
        readonly property string savedId: "c".repeat(64)
        readonly property string foundId: "d".repeat(64)

        function item(name) {
            const control = findChild(utility, "palace" + name)
            verify(control !== null, "Missing " + name)
            return control
        }

        function init() {
            app.roomListOpen = true
            app.propBagOpen = false
            app.userListOpen = false
            app.avatarEditorOpen = false
            app.roomTitle = "Atrium"
            app.communityRoomId = ""
            app.communityRoomName = ""
            app.communityInvite = ""
            app.communityRoomError = ""
            app.communityRoomPending = false
            app.requested = ""
            app.submit = true
            app.communityRooms = []
            item("CommunityName").clear()
        }

        function test_create_named_room_with_theme_and_wait_for_backend() {
            const field = item("CommunityName")
            const create = item("CommunityCreate")
            verify(!create.enabled)
            mouseClick(field)
            for (const key of [Qt.Key_G, Qt.Key_A, Qt.Key_R, Qt.Key_D, Qt.Key_E, Qt.Key_N])
                keyClick(key)
            verify(create.enabled)
            const theme = item("CommunityTheme")
            theme.forceActiveFocus()
            keyClick(Qt.Key_Down)
            compare(theme.currentValue, "dusk")
            app.submit = false
            mouseClick(create)
            compare(app.requested, "create:garden:dusk")
            compare(field.text, "garden")
            app.communityRoomError = "Room request rejected."
            compare(item("CommunityStatus").text, "Room request rejected.")
            app.submit = true
            field.forceActiveFocus()
            keyClick(Qt.Key_Return)
            compare(app.requested, "create:garden:dusk")
            app.communityRoomPending = true
            verify(!create.enabled)
            compare(item("CommunityStatus").text, "Room request pending…")
        }

        function test_discovery_saved_entry_forget_and_return() {
            app.roomTitle = "Lounge"
            app.communityRooms = [
                {id: savedId, name: "Clubhouse", theme: "forest", count: 0,
                 ownerId: app.localUserId, saved: true},
                {id: foundId, name: "Open studio", theme: "ocean", count: 2,
                 ownerId: app.selectedModerationUserId, saved: false}
            ]
            wait(30)
            const saved = item("CommunityForget-" + savedId)
            verify(saved.visible)
            verify(!item("CommunityForget-" + foundId).visible)
            mouseClick(saved)
            compare(app.requested, "forget:" + savedId)
            mouseClick(item("CommunityEnter-" + foundId))
            compare(app.requested, "enter:" + foundId)
            app.communityRoomId = foundId
            app.communityRoomName = "Open studio"
            verify(!item("CommunityEnter-" + foundId).enabled)
            compare(item("CommunityCurrent").text, "Current room: Open studio")
            const leave = item("CommunityLeave")
            compare(leave.text, "Return to Lounge")
            // The newly visible return button joins the Column at the next
            // polish pass. Send the pointer to its final on-screen position.
            waitForRendering(leave)
            mouseClick(leave)
            compare(app.requested, "leave:Lounge")
            mouseClick(item("RoomListAtrium"))
            compare(app.requested, "fixed:atrium")
        }

        function test_occupancy_change_preserves_pressed_room_button() {
            const room = {id: foundId, name: "Garden", count: 1, ownerId: app.localUserId}
            app.communityRooms = [room]
            const enter = item("CommunityEnter-" + foundId)
            waitForRendering(enter)
            mousePress(enter)
            app.communityRooms = [Object.assign({}, room, {count: 2})]
            compare(item("CommunityEnter-" + foundId), enter)
            mouseRelease(enter)
            compare(app.requested, "enter:" + foundId)
            app.communityRooms = [{id: savedId, saved: true, unavailable: true}, room]
            compare(item("CommunityEnter-" + foundId), enter)
        }

        function test_unavailable_bookmarks_can_be_forgotten_but_never_entered() {
            app.communityRooms = [{id: savedId, saved: true, unavailable: true}]
            wait(30)
            verify(!item("CommunityEnter-" + savedId).visible)
            verify(!item("CommunityEnter-" + savedId).enabled)
            mouseClick(item("CommunityForget-" + savedId))
            compare(app.requested, "forget:" + savedId)
        }

        function test_unicode_room_and_copy_paste_invitation() {
            const name = item("CommunityName")
            name.text = "🌿".repeat(36)
            verify(item("CommunityCreate").enabled)
            name.text = "🌿" + "x".repeat(36)
            verify(!item("CommunityCreate").enabled)
            verify(item("CommunityInvalidName").visible)

            app.communityRoomId = savedId
            app.communityRoomName = "A grove"
            app.communityInvite = "palace-room:encoded-example"
            mouseClick(item("CommunityShareToggle"))
            wait(30)
            mouseClick(item("CommunityCopyInvite"))
            compare(item("CommunityCopyInvite").text, "Copied")
            const input = item("CommunityInviteInput")
            verify(!input.visible)
            mouseClick(item("CommunityInviteToggle"))
            input.forceActiveFocus()
            keyClick(Qt.Key_V, Qt.ControlModifier)
            compare(input.text, app.communityInvite)
            const enter = item("CommunityInviteEnter")
            verify(enter.enabled)
            input.text = "palace-room:" + "x".repeat(889)
            verify(!enter.enabled)
            input.text = "not a room code"
            verify(!enter.enabled)
            verify(item("CommunityInvalidInvite").visible)
            input.text = app.communityInvite
            input.forceActiveFocus()
            keyClick(Qt.Key_Return)
            compare(app.requested, "enter:" + app.communityInvite)
        }

        function test_people_and_prop_entries() {
            app.roomListOpen = false
            app.userListOpen = true
            app.communityRoomId = foundId
            verify(!item("RoomLockButton").visible)
            mouseClick(item("WhisperUser"))
            compare(app.requested, "whisper:" + app.selectedModerationUserId)
            app.userListOpen = false
            app.propBagOpen = true
            mouseClick(item("EditAvatar"))
            verify(app.avatarEditorOpen)
            verify(!app.propBagOpen)
        }
    }
}
