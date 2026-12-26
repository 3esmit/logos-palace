import QtQuick
import QtQuick.Controls

Rectangle {
    id: statusBar

    property bool ready: false
    property int peerCount: 0
    property string deliveryState: "offline"
    property string syncState: "recovering"
    property string storageState: "offline"
    property bool lezReady: false
    property string palaceState: "closed"
    property bool localDevelopment: false
    property string doorPhase: "idle"

    objectName: "palaceConnectionStatus"
    readonly property string summary: (ready ? "Delivery " + deliveryState : "Connecting")
        + "   ·   " + peerCount + (peerCount === 1 ? " peer" : " peers")
        + "   ·   Sync " + syncState + "   ·   Storage " + storageState
        + "   ·   LEZ " + (lezReady ? "ok" : "off") + "   ·   Palace " + palaceState
        + (localDevelopment ? "   ·   Local development" : "")
        + "   ·   Door " + doorPhase

    color: "#f7f8fc"
    implicitHeight: 24
    Accessible.name: summary
    ToolTip.visible: statusHover.hovered && statusText.truncated
    ToolTip.delay: 400
    ToolTip.text: summary
    HoverHandler { id: statusHover }

    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: 1
        color: "#dfe2ee"
    }
    Rectangle {
        id: indicator
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 7
        height: 7
        radius: width / 2
        color: statusBar.ready && statusBar.deliveryState === "online" ? "#248565" : "#aa772d"
    }
    Text {
        id: statusText
        anchors.left: indicator.right
        anchors.leftMargin: 7
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        font.pixelSize: 11
        textFormat: Text.PlainText
        color: "#626980"
        text: statusBar.summary
    }
}
