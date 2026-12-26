pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: layer

    required property Item app

    objectName: "palaceDrawingLayer"
    clip: true

    readonly property var drawings: app.drawings
    readonly property bool showDrawings: app.showDrawings
    readonly property var colors: app.drawingColors
    readonly property string roomScope: app.roomScope
    readonly property int maximumPoints: 40
    readonly property int maximumSamples: maximumPoints * 4

    property var samples: []
    property string strokeMode: ""
    property int strokeColor: 0
    property int strokeWidth: 2
    property int samplingDistance: 5

    onDrawingsChanged: ink.requestPaint()
    onColorsChanged: ink.requestPaint()
    onShowDrawingsChanged: ink.requestPaint()
    onRoomScopeChanged: resetStroke()

    function resetStroke() {
        samples = []
        strokeMode = ""
        samplingDistance = 5
        ink.requestPaint()
    }

    function normalizedPoint(x, y) {
        return {
            x: Math.round(Math.max(0, Math.min(1, x / Math.max(1, width))) * 999),
            y: Math.round(Math.max(0, Math.min(1, y / Math.max(1, height))) * 999)
        }
    }

    function appendSample(x, y, lastSample) {
        const point = normalizedPoint(x, y)
        const previous = samples[samples.length - 1]
        if (previous) {
            const distance = Math.hypot(point.x - previous.x, point.y - previous.y)
            if (distance === 0 || (!lastSample && distance < samplingDistance))
                return
        }
        let updated = samples
        if (updated.length >= maximumSamples) {
            updated = updated.filter((_, index) =>
                index % 2 === 0 || index === updated.length - 1)
            samplingDistance *= 2
        }
        updated.push(point)
        samples = updated
        ink.requestPaint()
    }

    function strokePoints() {
        if (samples.length <= maximumPoints)
            return samples
        const last = samples.length - 1
        return Array.from({length: maximumPoints}, (_, index) =>
            samples[Math.round(index * last / (maximumPoints - 1))])
    }

    function encodePoint(point) {
        return ("00" + point.x).slice(-3) + ("00" + point.y).slice(-3)
    }

    function finishStroke(x, y) {
        if (strokeMode !== "") {
            appendSample(x, y, true)
            const points = strokePoints()
            if (points.length >= (strokeMode === "fill" ? 3 : 1)) {
                const command = "/draw " + strokeMode + " " + strokeColor
                    + " " + strokeWidth + " " + points.map(encodePoint).join("")
                app.sendDrawing(command)
            }
        }
        resetStroke()
    }

    function decodePoints(encoded) {
        if (typeof encoded !== "string" || !/^(?:[0-9]{6}){1,40}$/.test(encoded))
            return []
        const points = []
        for (let offset = 0; offset < encoded.length; offset += 6) {
            points.push({
                x: Number(encoded.slice(offset, offset + 3)),
                y: Number(encoded.slice(offset + 3, offset + 6))
            })
        }
        return points
    }

    function paintStroke(context, mode, color, lineWidth, points) {
        if (points.length === 0 || !colors[color] || ![2, 5, 9].includes(lineWidth))
            return

        const scaleX = width / 999
        const scaleY = height / 999
        const first = points[0]
        context.beginPath()
        context.fillStyle = colors[color]
        if (points.length === 1) {
            context.arc(first.x * scaleX, first.y * scaleY,
                        lineWidth / 2, 0, Math.PI * 2, false)
            context.fill()
            return
        }

        context.moveTo(first.x * scaleX, first.y * scaleY)
        for (let index = 1; index < points.length; ++index) {
            const point = points[index]
            context.lineTo(point.x * scaleX, point.y * scaleY)
        }
        if (mode === "fill" && points.length >= 3) {
            context.closePath()
            context.fill()
        }
        context.strokeStyle = colors[color]
        context.lineWidth = lineWidth
        context.lineCap = "round"
        context.lineJoin = "round"
        context.stroke()
    }

    Canvas {
        id: ink

        objectName: "palaceDrawingCanvas"
        anchors.fill: parent
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const context = getContext("2d")
            context.clearRect(0, 0, width, height)
            if (layer.showDrawings) {
                for (const drawing of layer.drawings) {
                    layer.paintStroke(context, drawing.mode, drawing.color,
                                      drawing.width, layer.decodePoints(drawing.points))
                }
            }
            if (layer.strokeMode !== "") {
                layer.paintStroke(context, layer.strokeMode, layer.strokeColor,
                                  layer.strokeWidth, layer.strokePoints())
            }
        }
    }

    MouseArea {
        objectName: "palaceDrawingSurface"
        anchors.fill: parent
        enabled: layer.app.drawOpen && layer.showDrawings && layer.app.roomUsable
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.CrossCursor
        preventStealing: true
        onEnabledChanged: if (!enabled) layer.resetStroke()
        onPressed: function(mouse) {
            layer.resetStroke()
            layer.strokeMode = layer.app.drawMode
            layer.strokeColor = layer.app.drawColor
            layer.strokeWidth = layer.app.drawWidth
            layer.appendSample(mouse.x, mouse.y, false)
        }
        onPositionChanged: function(mouse) {
            if (pressed && layer.strokeMode !== "")
                layer.appendSample(mouse.x, mouse.y, false)
        }
        onReleased: function(mouse) {
            layer.finishStroke(mouse.x, mouse.y)
        }
        onCanceled: layer.resetStroke()
    }
}
