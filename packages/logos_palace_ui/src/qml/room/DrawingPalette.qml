pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: palette

    required property Item app

    objectName: "palaceDrawingPalette"
    width: Math.max(0, Math.min(288, parent.width - 12))
    height: Math.max(0, Math.min(options.implicitHeight + 49, parent.height - 12))
    color: "#f7f8fc"
    radius: 12
    border.color: "#dfe2ee"
    visible: app.drawOpen && app.roomUsable
    z: 12
    clip: true

    readonly property bool canErase: app.ready
        && Array.isArray(app.localParticipant.drawings)
        && app.localParticipant.drawings.length > 0

    MouseArea {
        anchors.fill: parent
    }

    Rectangle {
        id: titleStrip
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
        height: 34
        color: "transparent"

        Text {
            anchors {
                left: parent.left
                leftMargin: 7
                right: closeButton.left
                rightMargin: 4
                verticalCenter: parent.verticalCenter
            }
            text: "Room drawing"
            elide: Text.ElideRight
            color: "#20243b"
            font.bold: true
            font.pixelSize: 14
        }

        ClassicButton {
            id: closeButton
            objectName: "palaceDrawingClose"
            anchors.right: parent.right
            width: 24
            height: 24
            anchors.verticalCenter: parent.verticalCenter
            quiet: true
            text: "×"
            hint: "Close room drawing"
            onClicked: palette.app.drawOpen = false
        }
    }

    ScrollView {
        id: scroll
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: titleStrip.bottom; margins: 6 }
        contentWidth: availableWidth
        contentHeight: options.implicitHeight
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        ColumnLayout {
            id: options
            width: scroll.availableWidth
            spacing: 5

            Label {
                text: "Drawings are public in this room."
                color: "#344962"
                font.pixelSize: 12
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5
                ClassicButton {
                    objectName: "palaceDrawingPen"
                    Layout.fillWidth: true
                    text: "Pencil"
                    hint: "Draw an open line"
                    checked: palette.app.drawMode === "pen"
                    onClicked: palette.app.drawMode = "pen"
                }
                ClassicButton {
                    objectName: "palaceDrawingFill"
                    Layout.fillWidth: true
                    text: "Filled region"
                    hint: "Draw a closed, filled shape"
                    checked: palette.app.drawMode === "fill"
                    onClicked: palette.app.drawMode = "fill"
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 3

                Repeater {
                    model: palette.app.drawingColors.length
                    delegate: ClassicButton {
                        id: swatch
                        required property int index
                        objectName: "palaceDrawingColor-" + index
                        Layout.fillWidth: true
                        Layout.preferredWidth: 24
                        Layout.minimumWidth: 0
                        height: 25
                        hint: "Ink color " + (index + 1) + ", " + palette.app.drawingColors[index]
                        checked: palette.app.drawColor === index
                        contentItem: Rectangle {
                            implicitHeight: 13
                            implicitWidth: 13
                            color: palette.app.drawingColors[swatch.index]
                            border.color: "#465974"
                        }
                        onClicked: palette.app.drawColor = index
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Label {
                    text: "Width"
                    color: "#344962"
                    font.pixelSize: 12
                }

                Repeater {
                    model: [2, 5, 9]
                    delegate: ClassicButton {
                        id: widthChoice
                        required property int modelData
                        objectName: "palaceDrawingWidth-" + modelData
                        Layout.fillWidth: true
                        hint: modelData + " pixel line width"
                        checked: palette.app.drawWidth === modelData
                        contentItem: Item {
                            implicitHeight: 14
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(24, parent.width)
                                height: widthChoice.modelData
                                radius: height / 2
                                color: "#263e5e"
                            }
                        }
                        onClicked: palette.app.drawWidth = modelData
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                ClassicButton {
                    objectName: "palaceDrawingUndo"
                    Layout.fillWidth: true
                    text: "Undo mine"
                    hint: "Remove your last drawing"
                    enabled: palette.canErase
                    onClicked: palette.app.sendDrawing("/draw undo")
                }

                ClassicButton {
                    objectName: "palaceDrawingClear"
                    Layout.fillWidth: true
                    text: "Clear mine"
                    hint: "Remove all your drawings in this room"
                    enabled: palette.canErase
                    onClicked: palette.app.sendDrawing("/draw clear")
                }
            }

            CheckBox {
                objectName: "palaceDrawingVisibility"
                Layout.fillWidth: true
                text: "Show room drawings"
                font.pixelSize: 12
                checked: palette.app.showDrawings
                onToggled: palette.app.showDrawings = checked
            }
        }
    }
}
