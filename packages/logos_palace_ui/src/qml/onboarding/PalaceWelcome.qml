import QtQuick
import QtQuick.Layouts
import "../room"

ColumnLayout {
    id: welcome

    required property Item app
    signal createRequested()
    signal joinRequested()
    signal recoverRequested()
    property bool direct: false
    property bool opening: false
    property string handoff: ""

    function openInvitation() {
        if (!direct || opening || !invitation.token)
            return
        opening = true
        app.openDirectInvite(invitation.token, function(submitted) {
            welcome.opening = false
            invitation.clear()
            welcome.handoff = submitted
                ? "Request sent. If nothing opens, paste your invitation into your browser."
                : "Browser unavailable. Paste your invitation into your browser to join."
        })
    }

    onVisibleChanged: if (!visible) direct = false
    onDirectChanged: {
        invitation.clear()
        handoff = ""
        if (direct)
            Qt.callLater(invitation.forceActiveFocus)
    }

    objectName: "palaceWelcome"
    Layout.fillWidth: true
    spacing: 16

    RowLayout {
        Layout.fillWidth: true
        spacing: 14

        Rectangle {
            Layout.preferredWidth: 60
            Layout.preferredHeight: 60
            Layout.alignment: Qt.AlignTop
            radius: 14
            color: "#efedfc"

            Roundhead {
                anchors.centerIn: parent
                width: 43
                height: 43
                expression: "wink"
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            Text {
                Layout.fillWidth: true
                text: welcome.direct ? "Palace Direto" : "Open a Palace"
                wrapMode: Text.Wrap
                color: "#20243b"
                font.weight: Font.DemiBold
                font.pixelSize: welcome.width < 340 ? 24 : 29
            }

            Text {
                Layout.fillWidth: true
                text: welcome.direct
                    ? "Join a separate chat in your browser. No Storage or LEZ setup required."
                    : "Join friends with an invitation or create your own rooms."
                wrapMode: Text.Wrap
                color: "#626980"
                font.pixelSize: 14
            }
        }
    }

    GridLayout {
        visible: !welcome.direct
        Layout.fillWidth: true
        columns: welcome.width < 380 ? 1 : 3
        columnSpacing: 8
        rowSpacing: 7

        OnboardingButton {
            objectName: "palaceJoinChoice"
            Layout.fillWidth: true
            primary: true
            text: "Join Palace"
            onClicked: welcome.joinRequested()
        }
        OnboardingButton {
            objectName: "palaceCreateChoice"
            Layout.fillWidth: true
            text: "Create Palace"
            onClicked: welcome.createRequested()
        }
        OnboardingButton {
            objectName: "palaceRecoverChoice"
            Layout.fillWidth: true
            text: "Recover Palace"
            onClicked: welcome.recoverRequested()
        }
    }

    ColumnLayout {
        visible: welcome.direct
        Layout.fillWidth: true
        spacing: 8

        OnboardingInput {
            id: invitation
            objectName: "palaceDirectInvitation"
            Layout.fillWidth: true
            enabled: !welcome.opening
            placeholderText: "Paste a Palace Direto link"
            Accessible.name: placeholderText
            echoMode: TextInput.Password
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            readonly property string token: {
                const match = /^https:\/\/palace-direto\.adoredknoll5\.chatgpt\.site\/#([0-9a-f]{64})$/.exec(text.trim())
                return match ? match[1] : ""
            }
            onTextChanged: welcome.handoff = ""
            onAccepted: welcome.openInvitation()
        }

        Text {
            objectName: "palaceDirectStatus"
            Layout.fillWidth: true
            readonly property bool invalid: invitation.text.length > 0 && !invitation.token
            text: invalid ? "Use the full Palace Direto link, including the key after #."
                : welcome.handoff || "Keep this link private. Anyone with it can join."
            wrapMode: Text.Wrap
            color: invalid ? "#a13a3a" : "#626980"
            font.pixelSize: 13
        }

        OnboardingButton {
            objectName: "palaceDirectOpen"
            Layout.fillWidth: true
            enabled: !welcome.opening && invitation.token.length > 0
            primary: true
            text: welcome.opening ? "Opening…" : "Open in browser"
            onClicked: welcome.openInvitation()
        }
    }

    OnboardingButton {
        objectName: "palaceDirectChoice"
        Layout.fillWidth: true
        enabled: !welcome.opening
        text: welcome.direct ? "← Palace options" : "Palace Direto · Web invitation"
        onClicked: welcome.direct = !welcome.direct
    }
}
