pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: editor

    required property Item app

    objectName: "palaceAvatarEditor"
    width: Math.max(0, Math.min(440, parent.width - 16))
    height: Math.max(0, Math.min(options.implicitHeight + 48, parent.height - 16))
    color: "#f7f8fc"
    border.color: "#dfe2ee"
    radius: 12
    visible: app.avatarEditorOpen === true && app.roomUsable
    clip: true
    z: 12

    readonly property string scope: app.roomScope
    readonly property var layers: app.localParticipant.avatarLayers || ({})
    readonly property var hiddenLayers: app.localParticipant.hiddenLayers || []
    readonly property string blank: "0".repeat(256)
    readonly property string artwork: artFor(currentLayer)
    readonly property bool wearable: /^[0-9a-f]{256}$/.test(layers[currentLayer] || "")
    readonly property bool worn: wearable && !hiddenLayers.includes(currentLayer)
    readonly property bool busy: !!pending[currentLayer]
    readonly property bool changed: artwork !== projectedArt(currentLayer)
    readonly property var previewLayers: {
        const preview = Object.assign({}, layers)
        for (const key of Object.keys(drafts))
            preview[key] = drafts[key].pixels
        return preview
    }
    readonly property var previewHidden: hiddenLayers.filter(key => key !== currentLayer)
    property string currentLayer: "face"
    property int ink: 1
    property var drafts: ({})
    property var pending: ({})
    property var statuses: ({})
    property string strokeStart: ""
    property var previousCell: null

    onScopeChanged: {
        drafts = ({})
        pending = ({})
        statuses = ({})
        strokeStart = ""
        previousCell = null
        currentLayer = "face"
    }
    onLayersChanged: Qt.callLater(checkProjections)
    onHiddenLayersChanged: Qt.callLater(checkProjections)

    function projectedArt(layer) {
        const value = layers[layer]
        return typeof value === "string" && /^[0-9a-f]{256}$/.test(value) ? value : blank
    }

    function artFor(layer) {
        return drafts[layer] ? drafts[layer].pixels : projectedArt(layer)
    }

    function setDraft(layer, pixels, undo) {
        const updated = Object.assign({}, drafts)
        updated[layer] = {pixels: pixels, undo: undo}
        drafts = updated
    }

    function history(layer) {
        return drafts[layer] ? drafts[layer].undo : []
    }

    function applyEdit(pixels) {
        if (pixels === artwork)
            return
        setDraft(currentLayer, pixels, history(currentLayer).concat(artwork).slice(-40))
    }

    function undo() {
        const undo = history(currentLayer).slice()
        if (undo.length)
            setDraft(currentLayer, undo.pop(), undo)
    }

    function cellAt(x, y) {
        return {x: Math.max(0, Math.min(15, Math.floor(16 * x / grid.width))),
                y: Math.max(0, Math.min(15, Math.floor(16 * y / grid.height)))}
    }

    function beginStroke(x, y) {
        strokeStart = artwork
        previousCell = cellAt(x, y)
        paintTo(x, y)
    }

    function paintTo(x, y) {
        if (!previousCell)
            return
        const next = cellAt(x, y)
        const dx = next.x - previousCell.x
        const dy = next.y - previousCell.y
        const steps = Math.max(1, Math.abs(dx), Math.abs(dy))
        const cells = artwork.split("")
        const digit = grid.alphabet[ink]
        for (let step = 0; step <= steps; ++step) {
            const column = Math.round(previousCell.x + dx * step / steps)
            const row = Math.round(previousCell.y + dy * step / steps)
            cells[row * 16 + column] = digit
        }
        previousCell = next
        const updated = cells.join("")
        if (updated !== artwork)
            setDraft(currentLayer, updated, history(currentLayer))
    }

    function endStroke() {
        if (previousCell && artwork !== strokeStart)
            setDraft(currentLayer, artwork, history(currentLayer).concat(strokeStart).slice(-40))
        strokeStart = ""
        previousCell = null
    }

    function starter() {
        const pixels = blank.split("")
        for (let y = 0; y < 16; ++y) {
            for (let x = 0; x < 16; ++x) {
                let digit = "0"
                if (currentLayer === "face" && y >= 9 && y <= 12) {
                    if ((x >= 3 && x <= 5) || (x >= 10 && x <= 12))
                        digit = (x + y) % 2 ? "6" : "7"
                }
                if (currentLayer === "head" && y >= 1 && y <= 7) {
                    if ((x >= 4 && x <= 11 && y <= 6) || (x >= 2 && x <= 13 && y === 7))
                        digit = y >= 5 ? "a" : "d"
                }
                if (currentLayer === "eyes" && y >= 4 && y <= 8) {
                    if ((x >= 2 && x <= 6) || (x >= 9 && x <= 13))
                        digit = y === 4 || y === 8 || [2, 6, 9, 13].includes(x) ? "1" : "e"
                    else if (y === 6 && x >= 7 && x <= 8)
                        digit = "1"
                }
                if (currentLayer === "body" && y >= 8 && y <= 14) {
                    if (y <= 10 || (x >= 9 && x <= 12 && y < 14) || (x >= 6 && x <= 9 && y === 14))
                        digit = y % 2 ? "5" : "6"
                }
                pixels[y * 16 + x] = digit
            }
        }
        applyEdit(pixels.join(""))
    }

    function setStatus(layer, text) {
        const next = Object.assign({}, statuses)
        next[layer] = text
        statuses = next
    }

    function clearPending(layer) {
        const next = Object.assign({}, pending)
        delete next[layer]
        pending = next
    }

    function checkProjections() {
        for (const layer of Object.keys(pending)) {
            const change = pending[layer]
            const projected = layers[layer] || ""
            if (projected === change.pixels
                    && (!projected || (!hiddenLayers.includes(layer)) === change.wear)) {
                if (change.publishingDraft) {
                    const updated = Object.assign({}, drafts)
                    delete updated[layer]
                    drafts = updated
                }
                clearPending(layer)
                setStatus(layer, !projected ? "Layer removed." : change.wear ? "Worn in this room." : "Hidden in this room.")
            }
        }
    }

    function publish(pixels, wear, publishingDraft) {
        if (busy || !scope || !app.roomUsable)
            return
        const layer = currentLayer
        const change = {pixels: pixels, wear: wear, publishingDraft: publishingDraft, sentAt: Date.now()}
        const next = Object.assign({}, pending)
        next[layer] = change
        pending = next
        setStatus(layer, "Waiting for room projection…")
        app.setAvatarLayer(layer, pixels, wear, function() {
            if (pending[layer] === change)
                checkProjections()
        }, function() {
            if (pending[layer] !== change)
                return
            clearPending(layer)
            setStatus(layer, "The room could not update this layer. Try again.")
        })
    }

    Timer {
        interval: 1000
        repeat: true
        running: Object.keys(editor.pending).length > 0
        onTriggered: {
            for (const layer of Object.keys(editor.pending)) {
                if (Date.now() - editor.pending[layer].sentAt >= 10000) {
                    editor.clearPending(layer)
                    editor.setStatus(layer, "The room has not confirmed this layer. You can retry.")
                }
            }
        }
    }

    MouseArea { anchors.fill: parent }

    Rectangle {
        id: titleStrip
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
        height: 32
        color: "transparent"
        Text {
            anchors { left: parent.left; leftMargin: 7; verticalCenter: parent.verticalCenter }
            text: "Avatar studio"
            color: "#20243b"
            font.weight: Font.DemiBold
            font.pixelSize: 15
        }
        ClassicButton {
            objectName: "palaceAvatarEditorClose"
            anchors.right: parent.right
            width: 28
            height: 28
            anchors.verticalCenter: parent.verticalCenter
            text: "×"
            hint: "Close avatar studio"
            onClicked: editor.app.avatarEditorOpen = false
        }
    }

    ScrollView {
        id: scroll
        anchors { left: parent.left; right: parent.right; top: titleStrip.bottom; bottom: parent.bottom; margins: 9 }
        contentWidth: availableWidth
        contentHeight: options.implicitHeight
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        ColumnLayout {
            id: options
            width: scroll.availableWidth
            spacing: 7

            Label {
                Layout.fillWidth: true
                text: "Publish each layer to wear it. Published art stays public when hidden."
                wrapMode: Text.Wrap
                font.pixelSize: 12
                color: "#626980"
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Repeater {
                    model: ["face", "head", "eyes", "body"]
                    delegate: ClassicButton {
                        required property string modelData
                        objectName: "palaceAvatarLayer-" + modelData
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        readonly property bool stored: !!editor.layers[modelData]
                        readonly property bool visibleArt: stored && !editor.hiddenLayers.includes(modelData)
                        text: modelData[0].toUpperCase() + modelData.slice(1) + (visibleArt ? " •" : "")
                        hint: "Edit " + modelData + (visibleArt ? ", worn" : stored ? ", hidden" : "")
                        checked: editor.currentLayer === modelData
                        onClicked: editor.currentLayer = modelData
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                AvatarArt {
                    id: grid
                    objectName: "palaceAvatarGrid"
                    Layout.preferredWidth: Math.min(208, Math.max(96, editor.parent.height - 268),
                                                    Math.max(64, options.width * 0.56))
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: width
                    grid: true
                    pixels: editor.artwork
                    MouseArea {
                        anchors.fill: parent
                        enabled: !editor.busy
                        acceptedButtons: Qt.LeftButton
                        preventStealing: true
                        cursorShape: Qt.CrossCursor
                        onPressed: function(mouse) { editor.beginStroke(mouse.x, mouse.y) }
                        onPositionChanged: function(mouse) { if (pressed) editor.paintTo(mouse.x, mouse.y) }
                        onReleased: function(mouse) {
                            editor.paintTo(mouse.x, mouse.y)
                            editor.endStroke()
                        }
                        onCanceled: editor.endStroke()
                    }
                }

                Rectangle {
                    id: portrait
                    color: "#ffffff"
                    border.color: "#dfe2ee"
                    radius: 10
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: grid.height

                    Label {
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 5 }
                        text: "Draft preview"
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 12
                        color: "#626980"
                    }

                    Item {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 9
                        width: Math.max(0, Math.min(portrait.width - 8, (portrait.height - 28) * 64 / 76, 122))
                        height: width * 76 / 64

                        Roundhead {
                            x: parent.width * 8 / 64
                            y: parent.height * 9 / 76
                            width: parent.width * 48 / 64
                            height: width
                            expression: String(editor.app.localParticipant.face || "happy")
                            faceColor: String(editor.app.localParticipant.faceColor || "yellow")
                        }
                        AvatarArt {
                            objectName: "palaceAvatarPreview"
                            anchors.fill: parent
                            layers: editor.previewLayers
                            hiddenLayers: editor.previewHidden
                        }
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 8
                columnSpacing: 4
                rowSpacing: 3
                Repeater {
                    model: grid.colors.length
                    delegate: ClassicButton {
                        id: swatch
                        required property int index
                        objectName: index === 0 ? "palaceAvatarEraser" : "palaceAvatarInk-" + index
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: 23
                        checked: editor.ink === index
                        hint: index === 0 ? "Eraser" : "Ink " + grid.colors[index]
                        contentItem: Rectangle {
                            implicitWidth: 16
                            implicitHeight: 13
                            color: swatch.index === 0 ? "#ffffff" : grid.colors[swatch.index]
                            border.color: swatch.checked ? "#5646d9" : "#dfe2ee"
                            radius: 6
                            Text {
                                anchors.centerIn: parent
                                visible: swatch.index === 0
                                text: "×"
                                color: "#626980"
                            }
                        }
                        onClicked: editor.ink = index
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                ClassicButton {
                    objectName: "palaceAvatarStarter"
                    text: "Starter"
                    hint: "Draw an editable starter pattern on this layer"
                    Layout.fillWidth: true
                    enabled: !editor.busy
                    onClicked: editor.starter()
                }
                ClassicButton {
                    objectName: "palaceAvatarUndo"
                    text: "Undo"
                    Layout.fillWidth: true
                    enabled: !editor.busy && editor.history(editor.currentLayer).length > 0
                    onClicked: editor.undo()
                }
                ClassicButton {
                    objectName: "palaceAvatarClear"
                    text: "Clear draft"
                    Layout.fillWidth: true
                    enabled: !editor.busy && editor.artwork !== editor.blank
                    onClicked: editor.applyEdit(editor.blank)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                ClassicButton {
                    objectName: "palaceAvatarPublish"
                    primary: true
                    text: editor.artwork === editor.blank ? "Remove layer" : "Publish layer"
                    Layout.fillWidth: true
                    enabled: !editor.busy && editor.changed && !!editor.scope
                    onClicked: editor.publish(editor.artwork === editor.blank ? "" : editor.artwork,
                                              editor.artwork !== editor.blank && (!editor.wearable || editor.worn), true)
                }
                ClassicButton {
                    objectName: "palaceAvatarWearToggle"
                    text: editor.worn ? "Hide layer" : "Wear layer"
                    Layout.fillWidth: true
                    enabled: !editor.busy && editor.wearable && !!editor.scope
                    onClicked: editor.publish(editor.layers[editor.currentLayer], !editor.worn, false)
                }
            }

            Label {
                Layout.fillWidth: true
                text: editor.statuses[editor.currentLayer]
                    || (editor.worn ? "Worn in this room." : editor.wearable ? "Hidden in this room." : "Unpublished layer.")
                wrapMode: Text.Wrap
                font.pixelSize: 11
                color: "#626980"
            }
        }
    }
}
