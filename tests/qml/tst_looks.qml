import QtQuick
import QtTest
import "../../packages/logos_palace_ui/src/qml/room" as Room

Item {
    width: 420
    height: 300

    Item {
        id: app

        property bool faceOpen: true
        property bool roomUsable: true
        property bool roomShortcutsEnabled: true
        property string palaceId: "home"
        property string localUserId: "alice"
        property string room: "atrium"
        readonly property string roomScope: roomUsable ? palaceId + "/" + room + "/" + localUserId : ""
        property var localParticipant: ({})
        property var activePropAsset: ({})
        property string localWornPropId
        property string lastSpeech
        property string lastWear
        property string lastRemoval
        property var accept
        property var reject

        function sendSpeech(text, onAccepted, onRejected) {
            lastSpeech = text
            accept = onAccepted
            reject = onRejected
        }
        function wearProp(propId) { lastWear = propId }
        function removeProp(propId) { lastRemoval = propId }
    }

    Room.FacePalette { id: palette; app: app }

    TestCase {
        name: "SavedLooks"
        when: windowShown

        function control(name) {
            const result = findChild(palette, "palace" + name)
            verify(result !== null, name)
            return result
        }

        function prop(handle) {
            return {available: true, propId: "hat", handle: handle.repeat(64)}
        }

        function init() {
            app.palaceId = ""
            app.palaceId = "home"
            app.room = "atrium"
            app.localUserId = "alice"
            app.roomUsable = true
            app.roomShortcutsEnabled = true
            app.faceOpen = true
            app.localParticipant = {userId: "alice", face: "wink", faceColor: "mint"}
            app.activePropAsset = prop("a")
            app.localWornPropId = ""
            app.lastWear = ""
            app.lastRemoval = ""
        }

        function test_save_reads_projection_and_shortcut_works_with_palette_closed() {
            mouseClick(control("Face-sad"))
            compare(app.lastSpeech, "/face sad mint")
            mouseClick(control("LookSlot-2"))
            mouseClick(control("SaveLook"))
            verify(control("LookDetails").text.includes("wink · mint"))
            app.room = "lounge"
            app.faceOpen = false
            app.lastSpeech = ""
            app.roomShortcutsEnabled = false
            keyClick(Qt.Key_2, Qt.ControlModifier)
            compare(app.lastSpeech, "")
            app.roomShortcutsEnabled = true
            keyClick(Qt.Key_2, Qt.ControlModifier)
            compare(app.lastSpeech, "/face wink mint")
            app.faceOpen = true
            mouseClick(control("ForgetLook"))
            verify(!control("WearLook").enabled)
            app.lastSpeech = ""
            keyClick(Qt.Key_2, Qt.ControlModifier)
            compare(app.lastSpeech, "")
        }

        function test_identity_and_palace_changes_forget_slots() {
            mouseClick(control("SaveLook"))
            verify(control("WearLook").enabled)
            app.localUserId = "bob"
            verify(!control("WearLook").enabled)
            app.localUserId = "alice"
            mouseClick(control("SaveLook"))
            verify(control("WearLook").enabled)
            app.palaceId = "another"
            verify(!control("WearLook").enabled)
            app.palaceId = "home"
            verify(!control("WearLook").enabled)
        }

        function test_only_matching_verified_prop_is_worn_after_face_acceptance() {
            app.localWornPropId = "hat"
            mouseClick(control("SaveLook"))
            app.localWornPropId = ""
            mouseClick(control("WearLook"))
            compare(app.lastWear, "")
            app.reject()
            compare(app.lastWear, "")
            mouseClick(control("WearLook"))
            app.activePropAsset = prop("b")
            app.accept()
            compare(app.lastWear, "")
            verify(control("LookDetails").text.includes("Prop unavailable"))
            app.activePropAsset = prop("a")
            mouseClick(control("WearLook"))
            app.accept()
            compare(app.lastWear, "hat")
        }

        function test_face_only_removes_prop_and_stale_callbacks_do_nothing() {
            mouseClick(control("SaveLook"))
            app.localWornPropId = "hat"
            mouseClick(control("WearLook"))
            app.room = "lounge"
            app.room = "atrium"
            app.accept()
            compare(app.lastRemoval, "")
            mouseClick(control("WearLook"))
            const previous = app.accept
            mouseClick(control("Face-happy"))
            previous()
            compare(app.lastRemoval, "")
            mouseClick(control("WearLook"))
            app.accept()
            compare(app.lastRemoval, "hat")
            compare(app.lastWear, "")
        }
    }
}
