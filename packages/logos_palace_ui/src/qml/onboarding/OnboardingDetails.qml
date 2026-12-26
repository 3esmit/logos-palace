import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: details

    required property Item app

    Layout.fillWidth: true
    spacing: 8

    readonly property bool manualJoin: app.onboardingMode === "join"
        && app.onboardingInvitation.trim().length === 0 && manual.checked

    function resetJoinMode() { manual.checked = false }

    function focusPassword() {
        onboardingPasswordInput.forceActiveFocus()
    }

    function focusTitle() {
        onboardingPalaceTitleInput.forceActiveFocus()
    }

    Text {
        Layout.fillWidth: true
        visible: details.app.onboardingMode !== "choose"
        text: "LEZ password"
        color: "#20243b"
        font.weight: Font.DemiBold
        font.pixelSize: 13
    }

    OnboardingInput {
        id: onboardingPasswordInput
        objectName: "palaceOnboardingLezPassword"
        Layout.fillWidth: true
        placeholderText: "Password for LEZ on this device"
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhNoPredictiveText
            | Qt.ImhSensitiveData
        maximumLength: 1024
        text: details.app.onboardingPassword
        visible: details.app.onboardingMode !== "choose"
        enabled: details.app.ready && !details.app.onboardingWorking
            && details.app.onboardingPhase !== "waiting-palace"
            && details.app.onboardingPhase !== "waiting-created-palace"
        Accessible.name: "LEZ password"
        onTextEdited: {
            details.app.onboardingPassword = text
            details.app.resetOnboardingAfterEdit()
        }
    }

    Text {
        Layout.fillWidth: true
        visible: details.app.onboardingMode !== "choose"
        text: "Display name"
        color: "#20243b"
        font.weight: Font.DemiBold
        font.pixelSize: 13
    }

    OnboardingInput {
        id: onboardingDisplayNameInput
        objectName: "palaceOnboardingDisplayName"
        Layout.fillWidth: true
        placeholderText: "Name shown in the Palace"
        maximumLength: 48
        text: details.app.onboardingDisplayName
        visible: details.app.onboardingMode !== "choose"
        enabled: details.app.ready && !details.app.onboardingWorking
            && details.app.onboardingPhase !== "waiting-palace"
            && details.app.onboardingPhase !== "waiting-created-palace"
        Accessible.name: "Display name"
        onTextEdited: {
            details.app.onboardingDisplayName = text
            details.app.resetOnboardingAfterEdit()
        }
    }

    CheckBox {
        id: manual
        objectName: "palaceManualJoin"
        text: "Enter connection details manually"
        font.pixelSize: 13
        palette.windowText: "#20243b"
        palette.highlight: "#5646d9"
        visible: details.app.onboardingMode === "join"
            && details.app.onboardingInvitation.trim().length === 0
        enabled: details.app.ready && !details.app.onboardingWorking
        onToggled: {
            if (!checked) {
                details.app.onboardingPalaceAddress = ""
                details.app.onboardingStorageCatalog = ""
                details.app.onboardingStoragePeerEndpoint = ""
            }
        }
    }

    Text {
        visible: details.app.onboardingMode === "recover"
            || details.manualJoin
        text: "Palace address"
        color: "#20243b"
        font.weight: Font.DemiBold
        font.pixelSize: 13
    }

    OnboardingInput {
        id: onboardingPalaceAddressInput
        objectName: "palaceOnboardingPalaceAddress"
        Layout.fillWidth: true
        placeholderText: "palace://existing-palace-id"
        maximumLength: 80
        text: details.app.onboardingPalaceAddress
        visible: details.app.onboardingMode === "recover"
            || details.manualJoin
        enabled: details.app.ready && !details.app.onboardingWorking
            && details.app.onboardingPhase !== "waiting-palace"
            && details.app.onboardingPhase !== "waiting-created-palace"
        Accessible.name: "Palace address"
        onTextEdited: {
            details.app.onboardingPalaceAddress = text
            details.app.resetOnboardingAfterEdit()
        }
        onAccepted: details.app.activateOnboarding()
    }

    Text {
        Layout.fillWidth: true
        text: "Shared room catalog (required for an existing Palace)"
        wrapMode: Text.Wrap
        color: "#20243b"
        font.weight: Font.DemiBold
        font.pixelSize: 13
        visible: details.manualJoin
            || details.app.onboardingMode === "recover"
    }

    OnboardingInput {
        id: onboardingStorageCatalogInput
        objectName: "palaceOnboardingStorageCatalog"
        Layout.fillWidth: true
        placeholderText: "Paste the catalog value shared by the Palace creator"
        maximumLength: 16384
        text: details.app.onboardingStorageCatalog
        visible: details.app.onboardingMode === "recover"
            || details.manualJoin
        enabled: details.app.ready && !details.app.onboardingWorking
            && details.app.onboardingPhase !== "waiting-palace"
            && details.app.onboardingPhase !== "waiting-created-palace"
        Accessible.name: "Shared room catalog"
        onTextEdited: {
            details.app.onboardingStorageCatalog = text
            details.app.resetOnboardingAfterEdit()
        }
    }

    Text {
        text: "Storage peer endpoint"
        color: "#20243b"
        font.weight: Font.DemiBold
        font.pixelSize: 13
        visible: details.manualJoin
    }

    OnboardingInput {
        id: onboardingStoragePeerEndpointInput
        objectName: "palaceOnboardingStoragePeerEndpoint"
        Layout.fillWidth: true
        placeholderText: "Paste the endpoint shared by the Palace creator"
        maximumLength: 16384
        text: details.app.onboardingStoragePeerEndpoint
        visible: details.manualJoin
        enabled: details.app.ready && !details.app.onboardingWorking
            && details.app.onboardingPhase !== "waiting-palace"
            && details.app.onboardingPhase !== "waiting-created-palace"
        Accessible.name: "Storage peer endpoint"
        onTextEdited: {
            details.app.onboardingStoragePeerEndpoint = text
            details.app.resetOnboardingAfterEdit()
        }
    }

    Text {
        visible: details.app.onboardingMode === "create"
        text: "New Palace title"
        color: "#20243b"
        font.weight: Font.DemiBold
        font.pixelSize: 13
    }

    OnboardingInput {
        id: onboardingPalaceTitleInput
        objectName: "palaceOnboardingPalaceTitle"
        Layout.fillWidth: true
        placeholderText: "Name for a new Palace"
        text: details.app.onboardingPalaceTitle
        visible: details.app.onboardingMode === "create"
        enabled: details.app.ready && !details.app.onboardingWorking
            && details.app.onboardingPhase !== "waiting-palace"
            && details.app.onboardingPhase !== "waiting-created-palace"
        Accessible.name: "New Palace title"
        onTextEdited: {
            details.app.onboardingPalaceTitle = text
            details.app.resetOnboardingAfterEdit()
        }
        onAccepted: details.app.activateOnboarding()
    }

    Rectangle {
        Layout.fillWidth: true
        visible: details.app.onboardingPhase !== "details" || !details.app.ready
        Layout.preferredHeight: Math.max(42, progressLabel.implicitHeight + 16)
        color: details.app.onboardingPhase === "error"
            ? "#fff0ee" : "#efedfc"
        border.color: details.app.onboardingPhase === "error"
            ? "#f3c4bf" : "#dfd9f8"
        radius: 8

        RowLayout {
            anchors.fill: parent
            anchors.margins: 7
            spacing: 7

            BusyIndicator {
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                running: details.app.onboardingWorking
                    || details.app.onboardingPhase === "waiting-palace"
                    || details.app.onboardingPhase
                        === "waiting-created-palace"
                visible: running
            }

            Text {
                Layout.fillWidth: true
                id: progressLabel
                textFormat: Text.PlainText
                text: details.app.onboardingProgressText()
                color: details.app.onboardingPhase === "error"
                    ? "#8a332c" : "#3c3077"
                font.pixelSize: 13
                wrapMode: Text.Wrap
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    OnboardingButton {
        objectName: "palaceOnboardingOpenButton"
        Layout.alignment: Qt.AlignRight
        Layout.fillWidth: details.width < 320
        primary: true
        text: details.app.onboardingButtonText()
        enabled: details.app.ready
            && details.app.onboardingMode !== "choose"
            && !details.app.onboardingWorking
            && details.app.onboardingPhase !== "waiting-palace"
            && details.app.onboardingPhase !== "waiting-created-palace"
            && (details.app.onboardingPhase === "authoring-rooms"
                || details.app.onboardingPhase === "error"
                || details.app.onboardingInputReady())
        Accessible.name: text
        onClicked: details.app.activateOnboarding()
    }
}
