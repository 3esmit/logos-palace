import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: overlay
    required property Item app

    objectName: "palaceOnboardingOverlay"
    anchors.fill: parent
    gradient: Gradient {
        GradientStop { position: 0; color: "#eeebfc" }
        GradientStop { position: 1; color: "#f7f8fc" }
    }
    z: 100

    function choose(mode) {
        app.onboardingMode = mode
        app.resetOnboardingAfterEdit()
        scroll.contentY = 0
        if (mode === "join")
            Qt.callLater(joinFlow.focusInvitation)
        else
            Qt.callLater(onboardingDetails.focusPassword)
    }

    function revealFocusedControl() {
        const window = overlay.Window.window
        if (!visible || !window || !window.activeFocusItem)
            return

        const focused = window.activeFocusItem
        let ancestor = focused.parent
        while (ancestor && ancestor !== onboardingContent)
            ancestor = ancestor.parent
        if (!ancestor)
            return

        const top = focused.mapToItem(scroll.contentItem, 0, 0).y
        const bottom = top + focused.height
        if (top < scroll.contentY)
            scroll.contentY = Math.max(0, top)
        else if (bottom > scroll.contentY + scroll.height)
            scroll.contentY = Math.min(scroll.contentHeight - scroll.height, bottom - scroll.height)
    }

    Connections {
        target: overlay.Window.window
        function onActiveFocusItemChanged() { Qt.callLater(overlay.revealFocusedControl) }
    }

    MouseArea { anchors.fill: parent }

    Rectangle {
        id: onboardingCard
        objectName: "palaceOnboardingCard"
        anchors.centerIn: parent
        readonly property int inset: width < 380 ? 14 : 24
        width: Math.max(0, Math.min(parent.width - 24, 540))
        height: Math.max(0, Math.min(parent.height - 24,
                                     onboardingContent.implicitHeight + caption.height + 3 * inset))
        radius: 14
        color: "#ffffff"
        border.color: "#dfe2ee"

        Rectangle {
            id: caption
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: onboardingCard.inset }
            height: 32
            color: "transparent"
            Text {
                anchors { left: parent.left; right: back.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                text: "Logos Palace"
                elide: Text.ElideRight
                color: "#5646d9"
                font.weight: Font.DemiBold
                font.pixelSize: 15
            }
            OnboardingButton {
                id: back
                objectName: "palaceOnboardingBack"
                visible: overlay.app.onboardingMode !== "choose"
                    && (overlay.app.onboardingPhase === "details"
                        || overlay.app.onboardingFailureStep === "invitation")
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                height: parent.height
                text: "← Back"
                onClicked: {
                    overlay.app.clearOnboardingPassword()
                    overlay.app.onboardingInvitation = ""
                    overlay.app.onboardingPalaceAddress = ""
                    overlay.app.onboardingStorageCatalog = ""
                    overlay.app.onboardingStoragePeerEndpoint = ""
                    overlay.app.resetOnboardingAfterEdit()
                    onboardingDetails.resetJoinMode()
                    overlay.app.onboardingMode = "choose"
                    scroll.contentY = 0
                }
            }
        }

        Flickable {
            id: scroll
            objectName: "palaceOnboardingScroll"
            anchors {
                top: caption.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: onboardingCard.inset
            }
            contentWidth: width
            contentHeight: onboardingContent.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}

            ColumnLayout {
                id: onboardingContent
                width: Math.max(0, scroll.width - (scroll.contentHeight > scroll.height ? 12 : 0))
                spacing: 13

                PalaceWelcome {
                    id: welcome
                    app: overlay.app
                    visible: overlay.app.onboardingMode === "choose"
                    onCreateRequested: overlay.choose("create")
                    onJoinRequested: overlay.choose("join")
                    onRecoverRequested: overlay.choose("recover")
                }

                CreatePalaceFlow { app: overlay.app }
                JoinPalaceFlow { id: joinFlow; app: overlay.app }
                RecoverPalaceFlow { app: overlay.app }

                Text {
                    Layout.fillWidth: true
                    visible: !welcome.direct
                    text: "Start Storage and LEZ in Logos Control. Room chat is public."
                    color: "#626980"
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }

                OnboardingDetails {
                    id: onboardingDetails
                    app: overlay.app
                    visible: overlay.app.onboardingMode !== "choose"
                }
            }
        }
    }
}
