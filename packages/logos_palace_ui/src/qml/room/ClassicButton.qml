import QtQuick
import QtQuick.Controls

Button {
    id: control

    property string hint: ""
    property bool pressedIn: down || checked
    property bool primary: false
    property bool quiet: false
    property string glyph: ""
    property bool iconOnly: false
    readonly property color ink: !enabled ? "#686e85" : primary ? "#ffffff"
        : pressedIn ? "#4635bc" : "#343950"

    implicitHeight: 30
    implicitWidth: Math.max(30, (iconOnly ? 0 : caption.implicitWidth) + (glyph ? (iconOnly ? 18 : 24) : 0) + 18)
    padding: 3
    font.pixelSize: 12
    font.weight: Font.DemiBold
    focusPolicy: Qt.StrongFocus
    Accessible.name: hint || text
    ToolTip.visible: hovered && (hint.length > 0 || iconOnly)
    ToolTip.delay: 400
    ToolTip.text: hint || text

    background: Rectangle {
        radius: Math.min(8, height / 3)
        color: !control.enabled ? (control.quiet ? "transparent" : "#eef0f6")
             : control.primary ? (control.down ? "#3f32a6" : control.hovered ? "#4939c5" : "#5646d9")
             : control.pressedIn ? "#e8e5ff"
             : control.hovered ? "#eeeff9" : control.quiet ? "transparent" : "#ffffff"
        border.width: control.visualFocus ? 2 : 1
        border.color: control.visualFocus ? (control.primary ? "#262149" : "#6352eb")
                    : control.quiet || control.primary ? "transparent"
                    : control.pressedIn ? "#b8aff9" : "#dfe2ee"
        Behavior on color { ColorAnimation { duration: 100 } }
    }
    contentItem: Item {
        implicitWidth: contents.implicitWidth
        implicitHeight: contents.implicitHeight
        Row {
            id: contents
            anchors.centerIn: parent
            spacing: 6
            Canvas {
                id: symbol
                visible: control.glyph.length > 0
                width: 18
                height: 18
                anchors.verticalCenter: parent.verticalCenter
                property color stroke: control.ink
                property string pathData: control.glyph
                onStrokeChanged: requestPaint()
                onPathDataChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    ctx.scale(width / 24, height / 24)
                    ctx.strokeStyle = stroke
                    ctx.lineWidth = 1.85
                    ctx.lineJoin = "round"
                    ctx.lineCap = "round"
                    ctx.path = pathData
                    ctx.stroke()
                }
            }
            Text {
                id: caption
                visible: !control.iconOnly
                anchors.verticalCenter: parent.verticalCenter
                text: control.text
                textFormat: Text.PlainText
                font: control.font
                color: control.ink
                width: Math.min(implicitWidth, Math.max(0, control.availableWidth - (symbol.visible ? 24 : 0)))
                elide: Text.ElideRight
            }
        }
    }
}
