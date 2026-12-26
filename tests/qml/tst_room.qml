import QtQuick
import QtTest
import "../../packages/logos_palace_ui/src/qml" as Palace
Item {
    id: window
    width: 1024
    height: 768
    QtObject {
        id: logos
        signal viewModuleReadyChanged(string moduleName, bool isReady)
        function module(name) { return mockBackend }
        function isViewModuleReady(name) { return true }
        property var deferred: null
        function watch(result, accept, reject) {
            if (result === "pending")
                deferred = accept
            else
                accept(result)
        }
    }
    QtObject {
        id: mockBackend
        property string roomTitle: "Atrium"
        property string roomBackgroundHandle: ""
        property string syncHealth: "fully_synchronized"
        property string deliverySessionStatus: "state=online"
        property string storageStatus: "storage=connected;catalog=ready"
        property string assetAuthoringState: "{\"version\":1,\"count\":0,\"sessionCount\":0,\"bundleLocked\":false,\"roomAssignments\":{\"atrium\":\"\",\"lounge\":\"\"},\"propAssignment\":null,\"assets\":[]}"
        property string assetAuthoringCapabilityState: "authority=unavailable;can_author_assets=0;reason=core-unavailable"
        property string assetImportStatus: "state=idle"
        property string activePropAsset: "{\"version\":1,\"available\":false}"
        property string lezState: "wallet=open;ready=1"
        property string identityState: "identity=alice"
        property string palaceState: "palace=open;id=home;entry_state=ready;authority=finalized"
        property string moderationState: "state=idle;kind=;action=;target="
        property string moderationCapabilityState: "authority=unavailable;can_ban_user=0;can_ban_prop=0;reason=core-unavailable;checkpoint="
        property string roomLockState: "room=;locked=0;can_set_room_lock=0"
        property string spotState: "vm=idle;action=;navigation=0;reason=not-started"
        property string spotActionId: ""
        property string spotReceipt: ""
        property string durableActionStatus: "state=idle;action=none;durable=none"
        property string storageBundleWorkflowStatus: "state=idle"
        property string palaceRegistrationWorkflowStatus: "state=idle;action=none;registration=none"
        property string onboardingWorkflowStatus: "state=complete"
        property string participantProjection: "[]"
        property string communityState: "{}"
        property string privateMessages: "{}"
        property string whisperRequest
        property string whisperReply: "ok;request=whisper-1"
        property string avatarRequest
        property int returnRequests: 0
        property string deliveryNodeStatus: '{"success":true,"connectedPeers":[]}'
        property string lastActionReceipt: ""
        property string sentText
        property string reply
        property int sends
        property point movedTo
        property string selectedSpot
        property string removed
        property string banned
        function storagePeerEndpoint() { return "unavailable" }
        function say(text) { sentText = text; ++sends; return reply }
        function whisper(userId, text, context) {
            whisperRequest = JSON.stringify({userId: userId, text: text, context: context})
            return whisperReply
        }
        function setAvatarLayer(layer, pixels, visible) {
            avatarRequest = JSON.stringify({layer: layer, pixels: pixels, visible: visible})
            const participants = JSON.parse(participantProjection)
            const local = participants.find(person => person.userId === "alice")
            local.avatarLayers = local.avatarLayers || ({})
            local.avatarLayers[layer] = pixels
            participantProjection = JSON.stringify(participants)
            return "ok;request=avatar-1"
        }
        function enterCommunityRoom(id) {
            const state = JSON.parse(communityState)
            state.active = id
            communityState = JSON.stringify(state)
            return "ok;request=room-1"
        }
        function leaveCommunityRoom() {
            ++returnRequests
            const state = JSON.parse(communityState)
            state.active = ""
            communityState = JSON.stringify(state)
            return "ok;request=room-2"
        }
        function moveAvatar(x, y) { movedTo = Qt.point(x, y); return "ok=move" }
        function useSpot(spotId) { selectedSpot = spotId; return "ok=door" }
        function removeProp(prop) { removed = prop; return "ok=remove" }
        function banProp(prop) { banned = prop; return "ok=ban" }
    }

    Palace.Main {
        id: palace
        anchors.fill: parent
    }
    Component {
        id: soundOutput
        Item {
            readonly property bool available: true
            readonly property bool failed: false
            property var sounds: []
            property int stopped: 0
            function play(name) { sounds = sounds.concat([name]) }
            function stop() { ++stopped }
        }
    }

    TestCase {
        name: "PalaceRoom"
        when: windowShown
        function item(name) {
            const result = findChild(palace, "palace" + name)
            verify(result !== null, "Missing " + name)
            return result
        }

        function project(speech, id) {
            mockBackend.participantProjection = JSON.stringify([
                {userId: "alice", displayName: "Alice", x: 2200, y: 4000,
                 speech: speech || "", speechId: id || "", present: true,
                 face: "wink", faceColor: "mint", props: ["hat"]},
                {userId: "bob", displayName: "Bob", x: 8000, y: 6200, present: true}
            ])
        }

        function init() {
            mockBackend.identityState = "identity=alice"
            palace.balloonPrefix = ""
            palace.showNames = true
            palace.balloonSpeed = "normal"
            palace.balloonTextSize = 14
            palace.tintBalloons = false
            palace.drawOpen = false
            palace.showDrawings = true
            palace.drawMode = "pen"
            palace.drawColor = 2
            palace.drawWidth = 5
            palace.soundsEnabled = false
            window.width = 1024
            window.height = 768
            mockBackend.roomTitle = "Atrium"
            mockBackend.spotActionId = ""
            mockBackend.spotState = "vm=idle"
            mockBackend.selectedSpot = ""
            mockBackend.communityState = "{}"
            mockBackend.privateMessages = "{}"
            mockBackend.whisperRequest = ""
            mockBackend.whisperReply = "ok;request=whisper-1"
            mockBackend.avatarRequest = ""
            mockBackend.returnRequests = 0
            mockBackend.movedTo = Qt.point(-1, -1)
            mockBackend.sends = 0
            mockBackend.sentText = ""
            mockBackend.reply = "ok;request=live-1;delivery=send-message"
            mockBackend.removed = ""
            mockBackend.banned = ""
            mockBackend.activePropAsset = '{"version":1,"available":false}'
            mockBackend.moderationCapabilityState = "authority=unavailable"
            palace.closeActiveUtilityPanel()
            palace.selectedModerationUserId = ""
            project()
            tryVerify(() => palace.roomUsable)
            const input = item("ChatInput")
            input.clear()
            input.forceActiveFocus()
            wait(20)
            item("ClearLog").clicked()
        }

        function test_public_drawing_gestures_and_visibility() {
            const surface = item("DrawingSurface")
            const x = Math.round(surface.width * 0.55)
            const y = Math.round(surface.height * 0.34)
            keyClick(Qt.Key_D, Qt.ControlModifier)
            tryCompare(item("DrawingPalette"), "visible", true)
            verify(surface.enabled)
            mouseClick(item("DrawingColor-3"))
            mouseClick(item("DrawingWidth-9"))
            compare(mockBackend.movedTo, Qt.point(-1, -1))
            compare(mockBackend.sends, 0)

            mouseClick(surface, x, y)
            compare(mockBackend.sends, 1)
            verify(/^\/draw pen 3 9 [0-9]{6}$/.test(mockBackend.sentText), mockBackend.sentText)
            compare(item("DrawingLayer").drawings.length, 0)
            mousePress(surface, x, y)
            for (let offset = 1; offset <= 180; ++offset)
                mouseMove(surface, x + offset, y + 30 * (offset % 2), 0)
            mouseRelease(surface, x + 180, y + 10)
            compare(mockBackend.sends, 2)
            verify(/^\/draw pen 3 9 [0-9]{240}$/.test(mockBackend.sentText), mockBackend.sentText)

            mouseClick(item("DrawingFill"))
            mouseClick(surface, x, y)
            compare(mockBackend.sends, 2)
            mousePress(surface, x, y)
            mouseMove(surface, x + 40, y)
            mouseMove(surface, x + 40, y + 40)
            mouseRelease(surface, x, y + 40)
            compare(mockBackend.sends, 3)
            verify(/^\/draw fill 3 9 (?:[0-9]{6}){3,40}$/.test(mockBackend.sentText), mockBackend.sentText)

            mouseClick(item("DrawingVisibility"))
            verify(!surface.enabled)
            verify(item("DrawingPalette").visible)
            mouseClick(item("DrawingWidth-5"))
            compare(mockBackend.movedTo, Qt.point(-1, -1))
            mouseClick(item("RoomMoveSurface"), x, y)
            tryVerify(() => mockBackend.movedTo.x >= 0)
            compare(mockBackend.sends, 3)
            keyClick(Qt.Key_D, Qt.ControlModifier)
            tryCompare(item("DrawingPalette"), "visible", false)
        }

        function test_drawing_projection_order_mute_and_own_actions() {
            const alice = {userId: "c".repeat(64), displayName: "Alice", x: 4800, y: 5000}
            const bob = {userId: "d".repeat(64), displayName: "Bob", x: 7100, y: 6100}
            const away = {userId: "offline", present: false}
            const pen = (order) => ({mode: "pen", color: 0, width: 2, points: "200300", order: order})
            const oversized = pen(9)
            oversized.points = "100200".repeat(41)
            alice.drawings = [pen(4), pen(2), oversized]
            bob.drawings = [pen(3), pen(1)]
            away.drawings = [pen(5)]
            mockBackend.identityState = "identity=" + alice.userId
            mockBackend.participantProjection = JSON.stringify([bob, alice, away])
            const layer = item("DrawingLayer")
            compare(layer.drawings.map(drawing => drawing.order), [1, 2, 3, 4])

            keyClick(Qt.Key_D, Qt.ControlModifier)
            verify(item("DrawingUndo").enabled)
            mouseClick(item("DrawingUndo"))
            compare(mockBackend.sentText, "/draw undo")
            mouseClick(item("DrawingClear"))
            compare(mockBackend.sentText, "/draw clear")
            compare(layer.drawings.length, 4)
            alice.drawings = []
            mockBackend.participantProjection = JSON.stringify([bob, alice, away])
            verify(!item("DrawingUndo").enabled)
            verify(!item("DrawingClear").enabled)
            compare(layer.drawings.map(drawing => drawing.order), [1, 3])
            keyClick(Qt.Key_D, Qt.ControlModifier)
            wait(200)
            mouseClick(item("ParticipantSelect"), 20, 20, Qt.RightButton)
            verify(item("MuteUser").visible)
            waitForRendering(item("MuteUser"))
            mouseClick(item("MuteUser"))
            compare(layer.drawings.length, 0)
            mouseClick(item("MuteUser"))
            compare(layer.drawings.map(drawing => drawing.order), [1, 3])
            compare(mockBackend.sends, 2)
            compare(mockBackend.banned, "")
        }

        function test_room_transition_cancels_drawing_drag() {
            keyClick(Qt.Key_D, Qt.ControlModifier)
            const layer = item("DrawingLayer")
            const surface = item("DrawingSurface")
            const x = Math.round(surface.width * 0.55)
            const y = Math.round(surface.height * 0.34)
            mousePress(surface, x, y)
            mouseMove(surface, x + 35, y + 45)
            verify(layer.samples.length > 0)
            mockBackend.roomTitle = "Lounge"
            compare(layer.samples.length, 0)
            mouseRelease(surface, x + 45, y + 55)
            compare(mockBackend.sends, 0)
            compare(mockBackend.movedTo, Qt.point(-1, -1))
        }

        function communityProjection(context, privateEntries) {
            const room = {id: "c".repeat(64), name: "Night garden", ownerId: "alice",
                          count: 1, theme: "forest", saved: true}
            mockBackend.communityState = JSON.stringify(
                {palaceId: "home", room: "atrium", userId: "alice", active: context, rooms: [room]})
            mockBackend.privateMessages = JSON.stringify(
                {palaceId: "home", room: "atrium", userId: "alice", context: context,
                 messages: privateEntries || []})
            return room
        }

        function test_clicking_a_peer_opens_their_private_conversation() {
            communityProjection("", [])
            mockBackend.participantProjection = JSON.stringify([
                {userId: "bob", displayName: "Bob", x: 800, y: 3200, present: true},
                {userId: "alice", displayName: "Alice", x: 7200, y: 7500, present: true}
            ])
            wait(230)
            mouseClick(item("ParticipantSelect"))
            tryCompare(palace, "whisperPeerId", "bob")
            tryCompare(item("WhisperInput"), "activeFocus", true)
            verify(!item("ChatInput").enabled)
            item("WhisperInput").text = "only for Bob"
            keyClick(Qt.Key_Return)
            compare(JSON.parse(mockBackend.whisperRequest).userId, "bob")
            compare(mockBackend.sends, 0)
            mouseClick(item("ParticipantSelect"))
            verify(!palace.whisperOpen)
            verify(item("ChatInput").enabled)
        }

        function test_main_whisper_is_independent_of_public_composer() {
            communityProjection("", [])
            const publicInput = item("ChatInput")
            publicInput.text = "unfinished public draft"
            mouseClick(item("WhisperToggle"))
            tryCompare(item("WhisperPanel"), "visible", true)
            verify(!publicInput.enabled)
            palace.openWhisper("bob")
            const privateInput = item("WhisperInput")
            tryCompare(privateInput, "enabled", true)
            privateInput.text = "private draft"
            mockBackend.whisperReply = "rejected=whisper-unavailable"
            mouseClick(item("WhisperSend"))
            compare(privateInput.text, "private draft")
            verify(item("WhisperStatus").text.length > 0)
            compare(mockBackend.sends, 0)
            compare(publicInput.text, "unfinished public draft")
            mockBackend.whisperReply = "ok;request=whisper-2"
            mouseClick(item("WhisperSend"))
            compare(JSON.parse(mockBackend.whisperRequest).userId, "bob")
            compare(JSON.parse(mockBackend.whisperRequest).text, "private draft")
            compare(privateInput.text, "")
            compare(mockBackend.sends, 0)

            mouseClick(item("WhisperClose"))
            tryCompare(publicInput, "enabled", true)
            compare(publicInput.text, "unfinished public draft")
            const incoming = {id: "incoming-1", senderId: "bob", recipientId: "alice",
                              text: "Only Alice sees this", createdAt: Math.floor(Date.now() / 1000)}
            communityProjection("", [incoming])
            tryVerify(() => palace.unreadWhispers.length > 0)
            mouseClick(item("WhisperToggle"))
            tryCompare(palace, "whisperPeerId", "bob")
            compare(palace.unreadWhispers.length, 0)
            privateInput.text = "old conversation"
            const separate = "c".repeat(64)
            const active = JSON.parse(mockBackend.communityState)
            active.active = separate
            mockBackend.communityState = JSON.stringify(active)
            tryCompare(palace, "communityRoomId", separate)
            compare(palace.privateMessages.length, 0)
            verify(!palace.whisperOpen)
            compare(privateInput.text, "")
            communityProjection(separate, [Object.assign({}, incoming, {id: "garden-1"})])
            compare(palace.unreadWhispers.length, 1)
            palace.openWhisper("bob")
            compare(palace.unreadWhispers.length, 0)
            communityProjection("", [incoming])
            compare(palace.unreadWhispers.length, 0)
            communityProjection(separate, [Object.assign({}, incoming, {id: "garden-1"})])
            compare(palace.unreadWhispers.length, 0)
            communityProjection("", [incoming, Object.assign({}, incoming, {id: "incoming-2"})])
            compare(palace.unreadWhispers.length, 1)
            verify(palace.communityRoomNameValid("🌸".repeat(36)))
            verify(!palace.communityRoomNameValid("🌸".repeat(37)))
        }

        function test_main_community_room_filters_presence_and_returns_via_door() {
            const room = communityProjection("", [])
            const alice = {userId: "alice", displayName: "Alice", room: "atrium",
                           palaceId: "home", communityId: room.id}
            const bob = {userId: "bob", displayName: "Bob", room: "atrium",
                         palaceId: "home", communityId: ""}
            mockBackend.participantProjection = JSON.stringify([alice, bob])
            compare(palace.participantCount, 1)
            compare(palace.participants[0].userId, "bob")

            keyClick(Qt.Key_G, Qt.ControlModifier)
            const enter = item("CommunityEnter-" + room.id)
            wait(30)
            mouseClick(enter)
            tryCompare(palace, "communityRoomId", room.id)
            verify(palace.roomScope.includes(room.id))
            compare(palace.participantCount, 1)
            compare(palace.participants[0].userId, "alice")
            palace.roomListOpen = false
            mouseClick(item("RoomDoor"))
            tryCompare(palace, "communityRoomId", "")
            compare(mockBackend.returnRequests, 1)
            compare(mockBackend.selectedSpot, "")
            compare(palace.roomTitle, "Atrium")
            compare(palace.participants[0].userId, "bob")
        }

        function test_main_avatar_editor_publishes_layer_through_backend() {
            mouseClick(item("AvatarToggle"))
            tryCompare(item("AvatarEditor"), "visible", true)
            mouseClick(item("AvatarLayer-head"))
            mouseClick(item("AvatarStarter"))
            mouseClick(item("AvatarPublish"))
            tryVerify(() => mockBackend.avatarRequest.length > 0)
            const request = JSON.parse(mockBackend.avatarRequest)
            compare(request.layer, "head")
            verify(/^[0-9a-f]{256}$/.test(request.pixels))
            verify(request.visible)
            compare(palace.localParticipant.avatarLayers.head, request.pixels)
            compare(mockBackend.sends, 0)
        }

        function test_faces_and_public_balloons() {
            compare(item("Roundhead").expression, "wink")
            compare(item("Roundhead").faceColor, "mint")
            mouseClick(item("ParticipantSelect"))
            verify(palace.faceOpen)
            mouseClick(item("Face-sad"))
            compare(mockBackend.sentText, "/face sad mint")
            mouseClick(item("Color-lilac"))
            compare(mockBackend.sentText, "/face sad lilac")
            // A successful request alone does not change the projected face.
            compare(item("Roundhead").expression, "wink")
            compare(item("Roundhead").faceColor, "mint")
            mockBackend.reply = "rejected=delivery-publish"
            mouseClick(item("Face-neutral"))
            verify(item("Face-wink").checked)
            mockBackend.reply = "ok;request=live-1;delivery=send-message"
            keyClick(Qt.Key_Escape)
            verify(!palace.faceOpen)
            const input = item("ChatInput")
            for (const test of [["Shout", "!"], ["Think", ":"], ["Sign", "^"], ["Talk", ""]]) {
                mouseClick(item("Balloon" + test[0]))
                verify(input.activeFocus)
                input.text = "Olá"
                keyClick(Qt.Key_Return)
                compare(mockBackend.sentText, (test[1] + " Olá").trim())
                project(mockBackend.sentText, test[0])
                const bubble = item("SpeechBubble")
                tryCompare(bubble, "visible", true)
                compare(bubble.prefix, test[1])
                compare(bubble.message, "Olá")
                compare(bubble.participantUserId, "alice")
            }
            mouseClick(item("BalloonShout"))
            input.text = ": a thought"
            keyClick(Qt.Key_Return)
            compare(mockBackend.sentText, ": a thought")
            input.text = ";)"
            keyClick(Qt.Key_Return)
            compare(mockBackend.sentText, ";)")
            input.text = "a".repeat(279)
            verify(!item("SayButton").enabled)
            mouseClick(item("NamesToggle"))
            verify(!item("NameTag").visible)
        }

        function test_observed_log_is_ordered_and_room_scoped() {
            keyClick(Qt.Key_L, Qt.ControlModifier)
            const log = item("RoomLog")
            tryCompare(log, "visible", true)
            const a = {room: "atrium", palaceId: "home", userId: "alice", displayName: "Alice",
                       speechId: "a:2", speech: "again",
                       recentSpeech: [{id: "a:1", order: 1, text: "again"},
                                      {id: "a:2", order: 3, text: "again"}]}
            const b = {room: "atrium", palaceId: "home", userId: "bob", displayName: "<b>Bob</b>",
                       speechId: "b:1", speech: "B",
                       recentSpeech: [{id: "b:1", order: 2, text: "B"}]}
            mockBackend.participantProjection = JSON.stringify([a, b])
            tryCompare(log, "entryCount", 3)
            const model = item("LogEntries").model
            compare(model.get(1).speaker, "<b>Bob</b>")
            compare(model.get(2).body, "again")
            a.x = 9000
            mockBackend.participantProjection = JSON.stringify([b, a])
            wait(20)
            compare(log.entryCount, 3)
            mouseClick(item("ClearLog"))
            compare(log.entryCount, 0)
            mockBackend.participantProjection = JSON.stringify([a, b])
            wait(20)
            compare(log.entryCount, 0)
            a.room = "lounge"
            mockBackend.participantProjection = JSON.stringify([a])
            tryCompare(palace, "participantCount", 0)
            compare(log.entryCount, 0)
            mockBackend.roomTitle = "Lounge"
            tryCompare(log, "entryCount", 2)
            compare(palace.participantCount, 1)
            mockBackend.roomTitle = "Atrium"
            tryCompare(palace, "participantCount", 0)
            compare(log.entryCount, 0)
            mockBackend.participantProjection = JSON.stringify([b])
            tryCompare(log, "entryCount", 1)
            compare(model.get(0).body, "B")
            b.palaceId = "another"
            mockBackend.participantProjection = JSON.stringify([b])
            compare(palace.participantCount, 0)
            logos.viewModuleReadyChanged("logos_palace_ui", false)
            compare(log.entryCount, 0)
            verify(!palace.logOpen)
            logos.viewModuleReadyChanged("logos_palace_ui", true)
        }

        function test_last_position_lasts_only_for_present_peer() {
            const me = {room: "atrium", palaceId: "home", userId: "alice",
                        x: null, y: null, present: true}
            mockBackend.participantProjection = JSON.stringify([me])
            compare(item("Participant").layoutMotionX, 2200)
            compare(item("Participant").participantMotionX, -1)
            mockBackend.participantProjection = "[]"
            mockBackend.participantProjection = JSON.stringify([me])
            compare(item("Participant").layoutMotionX, 5000)
            for (const size of [[420, 480], [640, 520], [800, 600], [900, 680], [1200, 774]]) {
                window.width = size[0]
                window.height = size[1]
                wait(20)
                const surface = item("RoomMoveSurface")
                verify(item("MoveRight").visible)
                verify(item("WearAssignedProp").visible)
                verify(surface.height > palace.roomCanvasVerticalInset + 1)
                for (const x of [0, 3400, 10000]) {
                    const point = palace.canvasPixelsToProtocol(
                        palace.roomX(x), palace.roomY(10000 - x))
                    compare(point.x, x)
                    compare(point.y, 10000 - x)
                }
                const input = item("ChatInput")
                verify(input.mapToItem(palace, 0, input.height).y
                       <= item("DeliveryStatus").mapToItem(palace, 0, 0).y)
            }
        }

        function test_prop_anchor_is_inside_selected_asset() {
            const asset = {width: 36, height: 24}
            palace.propDraftAnchorX = "35"
            palace.propDraftAnchorY = "23"
            verify(palace.propAnchorFits(asset))
            palace.propDraftAnchorY = "24"
            verify(!palace.propAnchorFits(asset))
            palace.propDraftAnchorX = "36"
            palace.propDraftAnchorY = "0"
            verify(!palace.propAnchorFits(asset))
            palace.propDraftAnchorX = ""
            palace.propDraftAnchorY = ""
        }

        function test_responsive_tools_stay_outside_room_and_chat() {
            const room = item("RoomView")
            const chat = item("ChatInput")
            const rooms = item("ToolboxRooms")
            const shout = item("BalloonShout")
            for (const width of [1024, 420, 640, 860, 979, 980, 1200]) {
                window.width = width
                window.height = width < 600 ? 520 : 720
                wait(50)
                for (const name of ["ToolboxRooms", "WhisperToggle", "AvatarToggle",
                                    "BackgroundModerationButton", "BalloonShout", "MoveRight"]) {
                    const control = item(name)
                    const top = control.mapToItem(palace, 0, 0)
                    const bottom = control.mapToItem(palace, control.width, control.height)
                    verify(control.visible && top.x >= 0 && bottom.x <= width, name + " at " + width)
                    verify(bottom.y <= room.y || top.y >= room.y + room.height, name + " overlaps room")
                    verify(bottom.y <= chat.mapToItem(palace, 0, 0).y, name + " overlaps chat")
                }
                compare(rooms.iconOnly, width < 980)
            }
            mouseClick(shout)
            compare(palace.balloonPrefix, "!")
            tryCompare(chat, "activeFocus", true)
        }

        function test_onboarding_invitation_first_and_back() {
            const previous = mockBackend.palaceState
            mockBackend.palaceState = "palace=closed"
            palace.onboardingMode = "choose"
            palace.onboardingPhase = "details"
            window.width = 460
            window.height = 520
            wait(80)
            mouseClick(item("JoinChoice"))
            const invitation = item("OnboardingInvitation")
            tryCompare(invitation, "activeFocus", true)
            verify(!item("OnboardingPalaceAddress").visible)
            palace.onboardingInvitation = JSON.stringify({
                palace: "palace://" + "b".repeat(64),
                storageCatalog: "catalog",
                storagePeerEndpoint: JSON.stringify({peerId: "peer", addrs: ["address"]})
            })
            verify(palace.applyOnboardingInvitation())
            verify(palace.onboardingResumeReady)
            palace.onboardingFail("storage", "rejected=storage-not-running")
            invitation.selectAll()
            keyClick(Qt.Key_Backspace)
            compare(palace.onboardingInvitation, "")
            compare(palace.onboardingPalaceAddress, "")
            compare(palace.onboardingStorageCatalog, "")
            compare(palace.onboardingStoragePeerEndpoint, "")
            verify(!palace.onboardingInputReady())
            wait(40)
            mouseClick(item("ManualJoin"))
            verify(item("OnboardingPalaceAddress").visible)
            palace.onboardingInvitation = "invalid"
            palace.onboardingPassword = "unsent"
            palace.activateOnboarding()
            compare(palace.onboardingFailureStep, "invitation")
            compare(palace.activateOnboarding(), "rejected=palace-invitation-invalid")
            mouseClick(item("OnboardingBack"))
            compare(palace.onboardingMode, "choose")
            compare(palace.onboardingPassword, "")
            compare(palace.onboardingInvitation, "")
            wait(40)
            mouseClick(item("RecoverChoice"))
            verify(item("OnboardingStorageCatalog").visible)
            mouseClick(item("OnboardingBack"))
            mockBackend.palaceState = previous
        }

        function test_prop_removal_never_bans_and_selection_clears() {
            const me = "a".repeat(64)
            const other = "b".repeat(64)
            mockBackend.identityState = "identity=" + me
            mockBackend.moderationCapabilityState =
                "authority=finalized;can_ban_prop=1;can_ban_user=1;can_delegate_moderator=1"
            const self = {userId: me, displayName: "Me", props: ["hat"]}
            mockBackend.participantProjection =
                JSON.stringify([self, {userId: other, displayName: "Friend"}])
            // The Qt Quick test window has no Basecamp image provider.
            for (let i = 0; i < 3; ++i)
                ignoreWarning(/.*Invalid image provider: image:\/\/basecamp-verified.*/)
            mockBackend.activePropAsset = JSON.stringify({
                version: 1, available: true, propId: "hat", layer: "head", anchorX: 1,
                anchorY: 1, width: 10, height: 20, handle: "c".repeat(64),
                contentSha256: "c".repeat(64)})
            compare(palace.localWornPropId, "hat")
            mouseClick(item("PropTrash"))
            compare(mockBackend.removed, "hat")
            compare(mockBackend.banned, "")
            mouseClick(item("UserListToggle"))
            verify(palace.userListOpen)
            verify(!item("BanUserButton").enabled)
            palace.selectedModerationUserId = me
            verify(!item("DelegateModeratorButton").enabled)
            palace.selectedModerationUserId = other
            verify(item("BanUserButton").enabled)
            mockBackend.participantProjection = JSON.stringify([self])
            compare(palace.selectedModerationUserId, "")
            verify(!item("BanUserButton").enabled)
            mouseClick(item("PropBag"))
            verify(palace.propBagOpen && !palace.userListOpen)
            keyClick(Qt.Key_Escape)
            verify(!palace.propBagOpen)
        }

        function test_chat_recall_and_panel_shortcuts() {
            const input = item("ChatInput")
            input.text = "first"
            keyClick(Qt.Key_Return)
            input.text = "second"
            keyClick(Qt.Key_Return)
            input.text = "draft"
            keyClick(Qt.Key_Up)
            compare(input.text, "second")
            keyClick(Qt.Key_Up)
            compare(input.text, "first")
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Down)
            compare(input.text, "draft")
            keyClick(Qt.Key_G, Qt.ControlModifier)
            verify(palace.roomListOpen)
            keyClick(Qt.Key_F, Qt.ControlModifier)
            verify(palace.userListOpen && !palace.roomListOpen)
            keyClick(Qt.Key_P, Qt.ControlModifier)
            verify(palace.propBagOpen && !palace.userListOpen)
            keyClick(Qt.Key_Escape)
            compare(input.text, "draft")
            keyClick(Qt.Key_Escape)
            compare(input.text, "")
            mockBackend.roomTitle = "Lounge"
            keyClick(Qt.Key_Up)
            compare(input.text, "")
        }

        function test_local_mute_and_balloon_lifetime_follow_user() {
            const other = {userId: "b".repeat(64), displayName: "Bob", x: 7100, y: 6100}
            const me = {userId: "a".repeat(64), displayName: "Me", x: 4800, y: 5000}
            mockBackend.identityState = "identity=" + me.userId
            mockBackend.participantProjection = JSON.stringify([other, me])
            wait(200)
            mouseClick(item("ParticipantSelect"), 20, 20, Qt.RightButton)
            verify(palace.userListOpen)
            verify(item("MuteUser").visible)
            waitForRendering(item("MuteUser"))
            mouseClick(item("MuteUser"))
            compare(palace.mutedUserIds, [other.userId])
            other.speech = "ignored"
            other.speechId = "1"
            mockBackend.participantProjection = JSON.stringify([other, me])
            wait(30)
            compare(item("RoomLog").entryCount, 0)
            verify(!item("SpeechBubble").visible)
            mouseClick(item("MuteUser"))
            other.speech = "hello"
            other.speechId = "2"
            mockBackend.participantProjection = JSON.stringify([other, me])
            tryCompare(item("RoomLog"), "entryCount", 1)
            tryCompare(item("SpeechBubble"), "visible", true)
            // A five-second-old balloon has expired at Fast, but would
            // still be live at Slow if its previous deadline were lost.
            palace.displayedPositions[other.userId].firstSeen -= 5000
            palace.balloonSpeed = "fast"
            other.x = 7200
            mockBackend.participantProjection = JSON.stringify([other, me])
            tryCompare(item("SpeechBubble"), "visible", false)
            palace.balloonSpeed = "slow"
            mockBackend.participantProjection = JSON.stringify([me, other])
            wait(30)
            mockBackend.participantProjection = JSON.stringify([other])
            wait(30)
            verify(!item("SpeechBubble").visible)
            compare(item("RoomLog").entryCount, 1)
            compare(mockBackend.sends, 0)
            compare(mockBackend.banned, "")
            palace.toggleLocalMute(other.userId)
            mockBackend.roomTitle = "Lounge"
            compare(palace.mutedUserIds.length, 0)
        }

        function test_public_sound_shortcut_and_local_opt_in() {
            const loader = item("AudioLoader")
            verify(!loader.active)
            loader.sourceComponent = soundOutput
            keyClick(Qt.Key_Y, Qt.ControlModifier)
            verify(item("RoomSounds").visible)
            verify(!item("PreviewSound").enabled)
            mouseClick(item("Sound-applause"))
            mouseClick(item("SendSound"))
            compare(mockBackend.sentText, ")applause")
            verify(!loader.active)
            mouseClick(item("Listen"))
            tryVerify(() => loader.item !== null)
            const output = loader.item
            mouseClick(item("PreviewSound"))
            compare(mockBackend.sends, 1)
            compare(output.sounds, ["applause"])
            const bob = {userId: "bob", displayName: "Bob", recentSpeech: []}
            function speak(text, secondsAgo) {
                const n = bob.recentSpeech.length + 1
                bob.recentSpeech.push({id: String(n), text: text, order: n,
                                      createdAt: Math.floor(Date.now() / 1000) - secondsAgo})
                mockBackend.participantProjection = JSON.stringify([bob])
            }
            speak(")boom", 45)
            speak(")pop/path", 0)
            speak(")https://example.invalid/audio", 0)
            tryCompare(item("RoomLog"), "entryCount", 3)
            compare(output.sounds.length, 1)
            palace.toggleLocalMute("bob")
            speak(")crunch", 0)
            wait(30)
            palace.toggleLocalMute("bob")
            speak(")pop welcome!", 0)
            tryCompare(item("RoomLog"), "entryCount", 4)
            compare(output.sounds, ["applause", "pop"])
            speak(")crunch", 0)
            tryCompare(item("RoomLog"), "entryCount", 5)
            compare(output.sounds.length, 2)
            mockBackend.roomTitle = "Lounge"
            compare(output.stopped, 1)
            keyClick(Qt.Key_S, Qt.ControlModifier)
            verify(!loader.active)
            verify(!item("PreviewSound").enabled)
            keyClick(Qt.Key_Escape)
            mouseClick(item("BalloonThink"))
            item("ChatInput").text = ")pop Hello"
            keyClick(Qt.Key_Return)
            compare(mockBackend.sentText, ")pop Hello")
        }

        function test_speech_preferences_apply_to_the_room() {
            project("Test", "announcement")
            mouseClick(item("PreferencesToggle"))
            verify(item("SpeechPreferences").visible)
            mouseClick(item("BalloonTextSize-18"))
            mouseClick(item("BalloonDelay-slow"))
            mouseClick(item("TintBalloons"))
            compare(item("BalloonText").font.pixelSize, 18)
            compare(item("SpeechBubble").speed, "slow")
            verify(item("SpeechBubble").tinted)
            keyClick(Qt.Key_D, Qt.ControlModifier)
            verify(!palace.preferencesOpen && palace.drawOpen)
            compare(mockBackend.sends, 0)
        }

        function test_chat_receipts() {
            const input = item("ChatInput")
            input.text = "   "
            keyClick(Qt.Key_Return)
            compare(mockBackend.sends, 0)
            input.text = "á".repeat(141)
            keyClick(Qt.Key_Return)
            compare(mockBackend.sends, 0)
            input.text = "á".repeat(140)
            mockBackend.reply = "rejected=delivery-publish;sender-banned"
            keyClick(Qt.Key_Return)
            compare(mockBackend.sends, 1)
            compare(input.text.length, 140)
            mockBackend.reply = "pending"
            mouseClick(item("SayButton"))
            keyClick(Qt.Key_Return)
            compare(mockBackend.sends, 2)
            input.text = "new draft"
            logos.deferred("ok;request=live-2;delivery=queued")
            compare(input.text, "new draft")
            mockBackend.reply = "ok;request=live-3;delivery=send-message"
            mouseClick(item("SayButton"))
            compare(mockBackend.sentText, "new draft")
            compare(input.text, "")
            verify(input.activeFocus)
        }

        function test_movement_and_door() {
            const surface = item("RoomMoveSurface")
            mouseClick(surface, Math.round(surface.width / 2), Math.round(surface.height / 3))
            verify(Math.abs(mockBackend.movedTo.x - 5000) < 20)
            verify(mockBackend.movedTo.y >= 0)
            palace.moveAvatar(450, 500)
            palace.moveAvatar(-40, 10500)
            tryCompare(mockBackend, "movedTo", Qt.point(0, 10000), 2000)
            item("ChatInput").forceActiveFocus()
            keyClick(Qt.Key_Left)
            compare(mockBackend.movedTo, Qt.point(0, 10000))
            keyClick(Qt.Key_Tab)
            keyClick(Qt.Key_Right)
            tryCompare(mockBackend, "movedTo", Qt.point(750, 10000), 2000)
            keyClick(Qt.Key_Right)
            verify(palace.pendingMove !== null)
            mockBackend.roomTitle = "Lounge"
            compare(palace.pendingMove, null)
            mockBackend.roomTitle = "Atrium"
            keyClick(Qt.Key_Tab)
            verify(item("ChatInput").activeFocus)
            mockBackend.spotState = "vm=pending"
            mockBackend.spotActionId = "123"
            verify(!item("RoomDoor").enabled)
            mockBackend.spotActionId = ""
            mouseClick(item("RoomDoor"))
            compare(mockBackend.selectedSpot, "door")
        }
    }
}
