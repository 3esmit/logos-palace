import QtQuick
import QtTest
import "../src/qml/onboarding"

Item {
    width: 510
    height: 480

    Item {
        id: app
        property var callback
        property int calls: 0
        property string token
        function openDirectInvite(value, completed) {
            calls++
            token = value
            callback = completed
        }
    }

    PalaceWelcome {
        id: welcome
        anchors.centerIn: parent
        width: parent.width - 24
        app: app
    }

    TestCase {
        name: "DirectInvite"
        when: windowShown

        readonly property string origin: "https://palace-direto.adoredknoll5.chatgpt.site"
        readonly property string key: "ab".repeat(32)
        readonly property string link: origin + "/#" + key
        property var field
        property var button

        function init() {
            app.calls = 0
            app.token = ""
            welcome.direct = true
            field = findChild(welcome, "palaceDirectInvitation")
            button = findChild(welcome, "palaceDirectOpen")
            tryCompare(field, "visible", true)
        }
        function cleanup() {
            welcome.direct = false
        }
        function test_onlyCanonicalInvitations() {
            for (const invalid of [
                "", key, origin, origin + "/#" + key.slice(1),
                link + "a", link + "?other", link.replace("https:", "http:"),
                link.replace("site", "site.invalid"), link.replace("site", "site@invalid"),
                link.replace("/#", "/?token="), link.replace("/#", "/path/#"),
                "file:///tmp/#" + key, "javascript:alert(1)", link + "\n" + link
            ]) {
                field.text = invalid
                compare(button.enabled, false)
                welcome.openInvitation()
            }
            compare(app.calls, 0)
        }
        function test_handoff() {
            field.text = " " + link + " "
            compare(field.echoMode, TextInput.Password)
            compare(button.enabled, true)
            button.clicked()
            welcome.openInvitation()
            compare(app.calls, 1)
            compare(app.token, key)
            compare(button.enabled, false)
            app.callback(true)
            compare(field.text, "")
            verify(welcome.handoff.includes("Request sent"))
            field.text = link
            compare(welcome.handoff, "")
            field.accepted()
            app.callback(false)
            compare(app.calls, 2)
            compare(field.text, "")
            verify(welcome.handoff.includes("Browser unavailable"))
        }
        function test_backClearsKey() {
            field.text = link
            findChild(welcome, "palaceDirectChoice").clicked()
            compare(field.text, "")
            compare(app.calls, 0)
        }
    }
}
