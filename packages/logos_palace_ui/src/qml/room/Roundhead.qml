import QtQuick

// Original vector artwork, drawn identically in the face picker and the room.
Canvas {
    id: head

    property string expression: "happy"
    property string faceColor: "yellow"
    readonly property color fill: {
        switch (faceColor) {
        case "peach": return "#ff995e"
        case "pink": return "#ff91bc"
        case "lilac": return "#b49aff"
        case "blue": return "#78caff"
        case "mint": return "#6adca5"
        default: return "#ffda42"
        }
    }
    onExpressionChanged: requestPaint()
    onFillChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.scale(width / 48, height / 48)
        ctx.lineCap = "round"
        ctx.lineWidth = 2
        ctx.strokeStyle = "#201b23"
        const shade = ctx.createLinearGradient(0, 3, 0, 46)
        shade.addColorStop(0, Qt.lighter(fill, 1.22))
        shade.addColorStop(0.6, fill)
        shade.addColorStop(1, Qt.darker(fill, 1.24))
        ctx.fillStyle = shade
        ctx.beginPath()
        ctx.arc(24, 24, 22.5, 0, 2 * Math.PI)
        ctx.fill()
        ctx.stroke()
        ctx.fillStyle = "#211a22"
        ctx.beginPath()
        ctx.ellipse(15, 13, 4.5, 10)
        if (expression !== "wink")
            ctx.ellipse(28.5, 13, 4.5, 10)
        ctx.fill()
        ctx.beginPath()
        if (expression === "wink") {
            ctx.moveTo(27, 20)
            ctx.quadraticCurveTo(31, 15, 35, 19)
        } else if (expression === "angry") {
            ctx.moveTo(12, 11)
            ctx.lineTo(21, 16)
            ctx.moveTo(36, 11)
            ctx.lineTo(27, 16)
        }
        if (expression === "neutral") {
            ctx.moveTo(15, 32)
            ctx.lineTo(33, 32)
        } else if (expression === "sad" || expression === "angry") {
            ctx.moveTo(13, 36)
            ctx.quadraticCurveTo(24, 24, 35, 36)
        } else {
            ctx.moveTo(10, 27)
            ctx.bezierCurveTo(16, 41, 32, 41, 38, 27)
        }
        ctx.stroke()
    }
}
