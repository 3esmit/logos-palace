import QtQuick
import QtTest
import "../../packages/logos_palace_ui/src/qml/room" as Room

Item {
    width: 680
    height: 430

    Item {
        id: app

        property bool roomUsable: true
        property bool preferencesOpen: true
        property bool showNames: true
        property int balloonTextSize: 14
        property string balloonSpeed: "normal"
        property bool tintBalloons: false
        property string localUserId: "alice"
        property string selectedModerationUserId: ""
        property var mutedUserIds: []
        property var activePropAsset: ({})
        property var displayedPositions: ({})

        function protocolCoordinate(value) { return value || 0 }
        function roomX(value) { return value || 0 }
        function roomY(value) { return value || 0 }
    }

    Room.ParticipantView {
        id: participant
        app: app
        participant: ({})
        participantIndex: 0
        participantCount: 1
    }

    Room.SpeechPreferences { id: panel; x: 8; y: 8; app: app }

    TestCase {
        name: "SpeechPreferences"
        when: windowShown

        property int eventNumber: 0

        function bubble() { return findChild(participant, "palaceSpeechBubble") }

        function control(name) {
            const item = findChild(panel, name)
            verify(item !== null, name)
            return item
        }

        function reveal(text, faceColor, age) {
            const started = Date.now() - (age || 0)
            app.displayedPositions = {bob: {x: 500, y: 220, firstSeen: started}}
            participant.participant = {
                userId: "bob", displayName: "Bob",
                speech: text, speechId: String(++eventNumber), faceColor: faceColor
            }
            return started
        }

        function init() {
            app.preferencesOpen = true
            app.balloonTextSize = 14
            app.balloonSpeed = "normal"
            app.tintBalloons = false
        }

        function test_controls_update_live_size_and_tint_from_avatar() {
            reveal("Hello there", "blue")
            tryCompare(bubble(), "visible", true)
            const text = findChild(bubble(), "palaceBalloonText")
            compare(text.font.pixelSize, 14)
            compare(bubble().fillColor, "#fffefa")

            mouseClick(control("palaceBalloonTextSize-18"))
            compare(text.font.pixelSize, 18)
            mouseClick(control("palaceTintBalloons"))
            verify(app.tintBalloons)
            const blue = String(bubble().fillColor)
            verify(bubble().fillColor.b > bubble().fillColor.r)
            reveal("Hello again", "mint")
            verify(bubble().fillColor.g > bubble().fillColor.b)
            verify(String(bubble().fillColor) !== blue)

            mouseClick(control("palaceSpeechPreferencesClose"))
            verify(!panel.visible)
            compare(text.font.pixelSize, 18)
        }

        function test_delay_changes_use_first_seen_and_never_revive_expired_balloon() {
            const started = reveal("Hello", "yellow", 4000)
            tryVerify(() => bubble().expiresAt - started === 5125)
            verify(bubble().visible)

            mouseClick(control("palaceBalloonDelay-fast"))
            tryCompare(bubble(), "visible", false)
            mouseClick(control("palaceBalloonDelay-slow"))
            wait(35)
            verify(!bubble().visible)

            const next = reveal("Hello", "yellow", 5200)
            tryCompare(bubble(), "visible", true)
            compare(bubble().expiresAt - next, 7175)
        }

        function test_slow_delay_extends_a_live_balloon_and_long_words_are_bounded() {
            const started = reveal("Hello", "blue", 100)
            tryVerify(() => bubble().expiresAt - started === 5125)
            mouseClick(control("palaceBalloonDelay-slow"))
            tryVerify(() => bubble().expiresAt - started === 7175)

            reveal("x".repeat(280), "blue")
            const text = findChild(bubble(), "palaceBalloonText")
            verify(bubble().width <= 260)
            verify(text.height <= bubble().height)
        }

        function test_sign_ignores_tint_and_delay() {
            app.balloonSpeed = "fast"
            app.tintBalloons = true
            reveal("^ Permanent sign", "pink", 60000)
            tryCompare(bubble(), "visible", true)
            compare(bubble().fillColor, "#fff3b4")
            tryCompare(bubble(), "expiresAt", 0)
        }
    }
}
