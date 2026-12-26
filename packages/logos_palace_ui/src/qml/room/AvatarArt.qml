import QtQuick

Canvas {
    id: art

    readonly property string alphabet: "0123456789abcdef"
    readonly property var colors: [
        "transparent", "#22293b", "#58647a", "#a5b6ce", "#ffffff",
        "#883a56", "#d4536d", "#ff9d9c", "#f8c693", "#edaa40",
        "#ffe376", "#537a48", "#8ad395", "#338eae", "#78d5eb", "#aa8be8"
    ]
    readonly property var layerOrder: ["face", "body", "eyes", "head"]
    property var layers: ({})
    property var hiddenLayers: []
    property bool grid: false
    property string pixels: ""

    onLayersChanged: requestPaint()
    onHiddenLayersChanged: requestPaint()
    onPixelsChanged: requestPaint()
    onGridChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()

    function paintPixels(context, data, x, y, unitX, unitY) {
        if (typeof data !== "string" || !/^[0-9a-f]{256}$/.test(data))
            return
        for (let index = 0; index < data.length; ++index) {
            if (data[index] === "0")
                continue
            const left = x + index % 16 * unitX
            const top = y + Math.floor(index / 16) * unitY
            context.fillStyle = colors[alphabet.indexOf(data[index])]
            context.fillRect(Math.round(left), Math.round(top),
                             Math.round(left + unitX) - Math.round(left),
                             Math.round(top + unitY) - Math.round(top))
        }
    }

    onPaint: {
        const context = getContext("2d")
        context.clearRect(0, 0, width, height)
        if (grid) {
            const unitX = width / 16
            const unitY = height / 16
            for (let row = 0; row < 16; ++row) {
                for (let column = 0; column < 16; ++column) {
                    context.fillStyle = (row + column) % 2 ? "#d0dae8" : "#edf2f9"
                    context.fillRect(column * unitX, row * unitY, unitX + 1, unitY + 1)
                }
            }
            paintPixels(context, pixels, 0, 0, unitX, unitY)
            context.strokeStyle = "#424e614a"
            context.lineWidth = 1
            context.beginPath()
            for (let line = 1; line < 16; ++line) {
                context.moveTo(Math.round(line * unitX) + 0.5, 0)
                context.lineTo(Math.round(line * unitX) + 0.5, height)
                context.moveTo(0, Math.round(line * unitY) + 0.5)
                context.lineTo(width, Math.round(line * unitY) + 0.5)
            }
            context.stroke()
            return
        }

        const scaleX = width / 64
        const scaleY = height / 76
        const origins = {face: [8, 9, 48], head: [8, 0, 48],
                         eyes: [8, 9, 48], body: [8, 28, 48]}
        for (const key of layerOrder) {
            if (hiddenLayers.includes(key))
                continue
            const origin = origins[key]
            paintPixels(context, layers[key], origin[0] * scaleX, origin[1] * scaleY,
                        origin[2] * scaleX / 16, origin[2] * scaleY / 16)
        }
    }
}
