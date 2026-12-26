import QtQuick
import QtTest
import "../../packages/logos_palace_ui/src/qml/room" as Room

// Opt-in integration test. This exercises the actual multimedia output.
TestCase {
    name: "RoomAudio"
    when: windowShown
    visible: true
    width: 640
    height: 500

    Item {
        id: room
        anchors.fill: parent
        property string roomScope: "home/Atrium/Me"
        property bool soundsOpen: true
        property bool soundsEnabled: false
        property bool roomUsable: true
        function sendSpeech(text) { fail("Preview attempted a public send") }
        Room.RoomSounds { id: sounds; app: room }
    }

    function test_local_audio_output() {
        const loader = findChild(sounds, "palaceAudioLoader")
        compare(loader.item, null)
        room.soundsEnabled = true
        tryCompare(sounds, "available", true, 5000)
        waitForRendering(sounds)
        const output = findChild(loader.item, "palaceRoomEffect")
        let starts = 0
        output.playingChanged.connect(function() {
            if (output.playing)
                ++starts
        })
        for (const name of ["pop", "boom", "crunch", "applause"]) {
            const before = starts
            mouseClick(findChild(sounds, "palaceSound-" + name))
            compare(sounds.selection, name)
            mouseClick(findChild(sounds, "palacePreviewSound"))
            tryVerify(() => starts === before + 1, 5000, "Expected playback for " + name)
            tryCompare(output, "playing", false, 4000)
            compare(loader.item.current, name)
        }
        compare(loader.item.synthesize("unknown"), "")
        room.soundsEnabled = false
        tryCompare(loader, "item", null)
        sounds.observe(")pop", Date.now() / 1000)
        compare(loader.item, null)
    }
}
