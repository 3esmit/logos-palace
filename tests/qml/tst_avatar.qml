import QtQuick
import QtTest
import "../../packages/logos_palace_ui/src/qml/room" as Room

Item {
    width: 760
    height: 560

    Item {
        id: app
        property bool avatarEditorOpen: true
        property bool roomUsable: true
        property string roomScope: "atrium/alice"
        property string localUserId: "alice"
        property string selectedModerationUserId: ""
        property bool showNames: true
        property var mutedUserIds: []
        property var activePropAsset: ({})
        property var displayedPositions: ({alice: {x: 580, y: 180}})
        property var localParticipant: ({userId: "alice", displayName: "Alice"})
        property var requests: []
        function roomX(value) { return value }
        function roomY(value) { return value }
        function protocolCoordinate(value) { return value || 0 }
        function setAvatarLayer(layer, art, worn, accepted, rejected) {
            requests = requests.concat({layer: layer, pixels: art, worn: worn,
                                        accepted: accepted, rejected: rejected})
        }
        function confirm(index) {
            const request = requests[index]
            const layers = Object.assign({}, localParticipant.avatarLayers || {})
            let hidden = (localParticipant.hiddenLayers || []).filter(layer => layer !== request.layer)
            if (request.pixels) {
                layers[request.layer] = request.pixels
                if (!request.worn)
                    hidden.push(request.layer)
            } else {
                delete layers[request.layer]
            }
            localParticipant = Object.assign({}, localParticipant, {avatarLayers: layers, hiddenLayers: hidden})
            request.accepted()
        }
    }

    Room.ParticipantView {
        id: participant
        app: app
        participant: app.localParticipant
        participantIndex: 0
        participantCount: 1
    }

    Room.AvatarEditor { id: editor; x: 8; y: 8; app: app }

    TestCase {
        name: "AvatarEditor"
        when: windowShown

        function click(name) {
            const target = findChild(editor, "palaceAvatar" + name)
            verify(target !== null, name)
            verify(target.enabled, name)
            mouseClick(target)
        }

        function init() {
            app.roomScope = ""
            app.roomScope = "atrium/alice"
            app.avatarEditorOpen = true
            app.requests = []
            app.localParticipant = {userId: "alice", displayName: "Alice"}
        }

        function test_brush_drag_erase_and_undo_are_local_until_projection() {
            const grid = findChild(editor, "palaceAvatarGrid")
            click("Ink-6")
            mousePress(grid, grid.width / 32, grid.height / 32)
            mouseMove(grid, grid.width * 13 / 32, grid.height / 32)
            mouseRelease(grid, grid.width * 13 / 32, grid.height / 32)
            compare(editor.artwork.slice(0, 7), "6666666")
            click("Eraser")
            mouseClick(grid, grid.width / 32, grid.height / 32)
            compare(editor.artwork.slice(0, 7), "0666666")
            click("Undo")
            compare(editor.artwork.slice(0, 7), "6666666")
            const projected = findChild(participant, "palaceAvatarArt")
            verify(!projected.layers.face)
            click("Publish")
            verify(/^[0-9a-f]{256}$/.test(app.requests[0].pixels))
            verify(!findChild(editor, "palaceAvatarPublish").enabled)
            verify(!projected.layers.face)
            app.confirm(0)
            tryCompare(editor, "busy", false)
            compare(projected.layers.face, app.requests[0].pixels)
        }

        function test_all_accessories_remain_independent_and_can_be_worn_together() {
            const names = ["head", "eyes", "body"]
            for (let index = 0; index < names.length; ++index) {
                click("Layer-" + names[index])
                click("Starter")
                click("Publish")
            }
            for (let index = 0; index < names.length; ++index)
                app.confirm(index)
            const projected = findChild(participant, "palaceAvatarArt")
            compare(Object.keys(projected.layers).sort(), ["body", "eyes", "head"])
            compare(projected.hiddenLayers.length, 0)

            click("Layer-head")
            tryCompare(editor, "busy", false)
            click("WearToggle")
            app.confirm(3)
            tryCompare(editor, "worn", false)
            compare(projected.hiddenLayers, ["head"])
            verify(!!projected.layers.eyes && !!projected.layers.body)
            click("WearToggle")
            app.confirm(4)
            tryCompare(editor, "worn", true)
            compare(projected.hiddenLayers.length, 0)
        }

        function test_rejection_and_scope_do_not_overwrite_new_drafts() {
            click("Starter")
            click("Publish")
            const before = editor.artwork
            app.requests[0].rejected()
            compare(editor.artwork, before)
            click("Publish")
            app.roomScope = "lounge/alice"
            compare(editor.artwork, editor.blank)
            click("Layer-head")
            click("Starter")
            const draft = editor.artwork
            app.requests[1].rejected()
            compare(editor.artwork, draft)
            click("Clear")
            compare(editor.artwork, editor.blank)
            click("Undo")
            compare(editor.artwork, draft)
        }
    }
}
