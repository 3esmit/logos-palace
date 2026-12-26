import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    required property Item app
    function focusInvitation() { invitation.forceActiveFocus() }
    visible: app.onboardingMode === "join"
    Layout.fillWidth: true
    spacing: 6

    Text {
        Layout.fillWidth: true
        text: "Join Palace"
        color: "#20243b"
        font.bold: true
        font.pixelSize: 24
    }
    Text {
        Layout.fillWidth: true
        text: "Paste the invitation shared by the Palace creator."
        color: "#626980"
        wrapMode: Text.Wrap
        font.pixelSize: 14
    }
    OnboardingInput {
        id: invitation
        objectName: "palaceOnboardingInvitation"
        Layout.fillWidth: true
        placeholderText: "Paste your invitation here"
        maximumLength: 32768
        text: app.onboardingInvitation
        enabled: app.ready && !app.onboardingWorking
        Accessible.name: "Palace invitation"
        onTextEdited: {
            // A previously parsed invitation must never become an invisible
            // manual destination when the invitation is edited or cleared.
            app.onboardingPalaceAddress = ""
            app.onboardingStorageCatalog = ""
            app.onboardingStoragePeerEndpoint = ""
            app.onboardingInvitation = text
            app.resetOnboardingAfterEdit()
        }
    }
}
