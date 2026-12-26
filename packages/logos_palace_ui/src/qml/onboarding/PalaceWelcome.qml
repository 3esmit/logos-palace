import QtQuick
import QtQuick.Layouts
import "../room"

ColumnLayout {
    id: welcome

    required property Item app
    signal createRequested()
    signal joinRequested()
    signal recoverRequested()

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
                text: "Open a Palace"
                wrapMode: Text.Wrap
                color: "#20243b"
                font.weight: Font.DemiBold
                font.pixelSize: welcome.width < 340 ? 24 : 29
            }

            Text {
                Layout.fillWidth: true
                text: "Join friends with an invitation or create your own rooms."
                wrapMode: Text.Wrap
                color: "#626980"
                font.pixelSize: 14
            }
        }
    }

    GridLayout {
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
}
