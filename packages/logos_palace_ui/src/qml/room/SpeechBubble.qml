import QtQuick

Item {
    id: bubble

    required property string participantUserId
    required property string speechId
    required property double firstSeen
    required property bool muted
    required property string text
    required property real centerX
    required property real centerY
    required property real canvasWidth
    required property real canvasHeight
    objectName: "palaceSpeechBubble"
    property int textSize: 14
    property string speed: "normal"
    property bool tinted: false
    property color faceFill: "#ffda42"

    readonly property color fillColor: sign ? "#fff3b4"
        : tinted ? Qt.rgba(0.62 + faceFill.r * 0.38, 0.62 + faceFill.g * 0.38,
                           0.62 + faceFill.b * 0.38, 1) : "#fffefa"

    readonly property string prefix: /^[!:^]\s*\S/.test(text) ? text[0] : ""
    readonly property string message: prefix ? text.slice(1).trim() : text
    readonly property bool sign: prefix === "^"
    readonly property bool thought: prefix === ":"
    readonly property bool shout: prefix === "!"
    readonly property real pad: shout || thought ? 15 : 10
    readonly property real leftEdge: Math.max(2, Math.min(canvasWidth - width - 2, centerX - width / 2))
    readonly property real tailX: Math.max(16, Math.min(width - 16, centerX - leftEdge))
    readonly property real aboveSpace: centerY - 40
    readonly property real doorSpace: Math.abs(centerX - canvasWidth / 2) < width / 2 + 75 ? 44 : 0
    readonly property real belowSpace: canvasHeight - centerY - 68 - doorSpace
    readonly property bool below: height > aboveSpace && belowSpace > aboveSpace
    readonly property string eventKey: participantUserId + "/" + speechId
    property bool showing: false
    property string activeEventKey: ""
    property double localFirstSeen: 0
    property double expiresAt: 0
    property bool expired: false
    // Shared with the current author's presentation record until the next
    // utterance. Reassigning a delegate must preserve an elapsed deadline.
    property var clock: null
    property var activeClock: null

    width: Math.max(48, Math.min(canvasWidth - 4, 260, Math.max(76, words.implicitWidth + 2 * pad)))
    height: Math.min(Math.max(44, aboveSpace, belowSpace), words.implicitHeight + 2 * pad)
    x: parent.width / 2 + leftEdge - centerX
    y: parent.height / 2 + (below ? 64 : -height - 37)
    visible: text.length > 0 && showing && !muted
    Accessible.name: message

    // Changing the delay retimes a live balloon from its original arrival.
    // An elapsed deadline stays expired until a different utterance arrives.
    function updateLifetime() {
        const now = Date.now()
        lifetime.stop()
        if (activeEventKey !== eventKey || activeClock !== clock) {
            activeClock = clock
            activeEventKey = eventKey
            localFirstSeen = now
            expiresAt = clock ? clock.deadline : 0
            expired = clock ? clock.expired : false
        }
        if (expiresAt > 0 && expiresAt <= now) {
            expired = true
            if (clock)
                clock.expired = true
        }

        if (!text.length || expired || sign) {
            showing = text.length > 0 && !expired
            return
        }

        const factor = speed === "fast" ? 0.7 : speed === "slow" ? 1.4 : 1
        const duration = Math.round(Math.min(20000, 4800 + message.length * 65) * factor)
        const started = firstSeen > 0 ? Math.min(firstSeen, localFirstSeen) : localFirstSeen
        expiresAt = started + duration
        const remaining = expiresAt - now
        expired = remaining <= 0
        if (clock) {
            clock.deadline = expiresAt
            clock.expired = expired
        }
        showing = !expired
        if (showing) {
            lifetime.interval = Math.ceil(remaining)
            lifetime.start()
        }
    }
    Component.onCompleted: updateLifetime()
    onEventKeyChanged: Qt.callLater(updateLifetime)
    onFirstSeenChanged: Qt.callLater(updateLifetime)
    onClockChanged: Qt.callLater(updateLifetime)
    onSpeedChanged: Qt.callLater(updateLifetime)
    Timer { id: lifetime; onTriggered: bubble.updateLifetime() }

    Canvas {
        id: outline
        anchors.fill: parent
        anchors.topMargin: -12
        anchors.bottomMargin: -12
        visible: bubble.visible

        property string style: bubble.prefix
        property bool flipped: bubble.below
        property real tip: bubble.tailX
        property color fill: bubble.fillColor
        onStyleChanged: requestPaint()
        onFlippedChanged: requestPaint()
        onTipChanged: requestPaint()
        onFillChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.translate(0, 12)
            const w = bubble.width
            const h = bubble.height
            if (flipped) {
                ctx.translate(0, h)
                ctx.scale(1, -1)
            }
            ctx.lineWidth = 1.7
            ctx.lineJoin = "round"
            ctx.fillStyle = fill
            ctx.strokeStyle = "#172032"
            ctx.beginPath()
            if (bubble.sign) {
                ctx.rect(1, 1, w - 2, h - 2)
                ctx.rect(4, 4, w - 8, h - 8)
            } else if (bubble.shout || bubble.thought) {
                // Traverse the same perimeter with rays or rounded lobes.
                const a = 8, b = w - 8, c = h - 8
                const edge = function(x1, y1, x2, y2, dx, dy) {
                    const n = Math.max(2, Math.round(Math.hypot(x2 - x1, y2 - y1) / 17))
                    for (let i = 0; i < n; ++i) {
                        const x = x1 + (x2 - x1) * (i + 0.5) / n
                        const y = y1 + (y2 - y1) * (i + 0.5) / n
                        const endX = x1 + (x2 - x1) * (i + 1) / n
                        const endY = y1 + (y2 - y1) * (i + 1) / n
                        if (bubble.shout) {
                            ctx.lineTo(x + dx * 7, y + dy * 7)
                            ctx.lineTo(endX, endY)
                        } else {
                            ctx.quadraticCurveTo(x + dx * 13, y + dy * 13, endX, endY)
                        }
                    }
                }
                ctx.moveTo(a, a)
                edge(a, a, b, a, 0, -1)
                edge(b, a, b, c, 1, 0)
                edge(b, c, a, c, 0, 1)
                edge(a, c, a, a, -1, 0)
            } else {
                ctx.roundedRect(1, 1, w - 2, h - 2, 13, 13)
            }
            ctx.fill()
            ctx.stroke()
            if (bubble.thought) {
                for (let i = 0; i < 2; ++i) {
                    ctx.beginPath()
                    ctx.arc(tip + i * 4, h + 1 + i * 7, 4 - i * 1.7, 0, 2 * Math.PI)
                    ctx.fill()
                    ctx.stroke()
                }
            } else if (!bubble.sign) {
                ctx.beginPath()
                const base = h - (bubble.shout ? 9 : 2)
                ctx.moveTo(tip - 8, base)
                ctx.lineTo(tip, h + 10)
                ctx.lineTo(tip + 5, base)
                ctx.fill()
                ctx.stroke()
            }
        }
    }

    Text {
        id: words
        objectName: "palaceBalloonText"
        anchors.centerIn: parent
        width: Math.max(1, bubble.width - 2 * bubble.pad)
        height: Math.max(1, bubble.height - 2 * bubble.pad)
        text: bubble.message
        textFormat: Text.PlainText
        color: "#131926"
        font.pixelSize: Math.max(12, Math.min(18, bubble.textSize))
        font.bold: bubble.shout || bubble.sign
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        clip: true
    }
}
