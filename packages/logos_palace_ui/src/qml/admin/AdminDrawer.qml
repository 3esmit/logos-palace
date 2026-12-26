import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../room"

Rectangle {
    id: drawer

    required property Item app
    signal closed()

    objectName: "palaceAdminDrawer"
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    width: Math.min(parent.width - 24, 340)
    z: 80
    color: "#f7f8fc"
    border.color: "#dfe2ee"

    Flickable {
        objectName: "palaceAdminContent"
        anchors.fill: parent
        anchors.margins: 12
        contentWidth: width
        contentHeight: drawerContent.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: drawerContent
            width: parent.width
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: "Admin"
                    color: "#20243b"
                    font.bold: true
                    font.pixelSize: 20
                }
                ClassicButton {
                    objectName: "palaceAdminClose"
                    text: "Close"
                    onClicked: drawer.closed()
                }
            }

            RoomSettings {
                Layout.fillWidth: true
                app: drawer.app
                onOpenAssets: {
                    drawer.app.adminDrawerOpen = false
                    drawer.app.backgroundModerationOpen = true
                }
            }
            AssetLibrary {
                Layout.fillWidth: true
                app: drawer.app
                onOpenAuthoring: {
                    drawer.app.adminDrawerOpen = false
                    drawer.app.backgroundModerationOpen = true
                }
            }
            PeopleModeration {
                Layout.fillWidth: true
                app: drawer.app
            }
            PropSettings {
                Layout.fillWidth: true
                app: drawer.app
            }
            DiagnosticsPanel {
                Layout.fillWidth: true
                app: drawer.app
            }
        }
    }
}
