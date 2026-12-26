import QtQuick
import QtMultimedia

// Loaded only on local opt-in. This file is the only multimedia dependency.
Item {
    id: player

    readonly property bool available: devices.audioOutputs.length > 0
    readonly property bool failed: effect.status === SoundEffect.Error
    property string current: ""
    property bool pending: false

    MediaDevices { id: devices }
    SoundEffect {
        id: effect
        objectName: "palaceRoomEffect"
        volume: 0.32
        onStatusChanged: {
            if (status === SoundEffect.Ready && player.pending) {
                player.pending = false
                play()
            } else if (status === SoundEffect.Error) {
                player.pending = false
            }
        }
    }
    function stop() {
        pending = false
        effect.stop()
    }
    function play(name) {
        if (!available)
            return
        if (current === name && effect.status === SoundEffect.Ready) {
            effect.play()
            return
        }
        const url = synthesize(name)
        if (!url)
            return
        stop()
        current = name
        pending = true
        effect.source = url
    }

    // Qt.btoa encodes Unicode text. WAV samples must be encoded byte for byte.
    function base64(bytes) {
        const chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        let result = ""
        for (let i = 0; i < bytes.length; i += 3) {
            const group = (bytes[i] << 16) | (bytes[i+1] << 8) | bytes[i+2]
            result += chars[(group >> 18) & 63] + chars[(group >> 12) & 63]
                + (i+1 < bytes.length ? chars[(group >> 6) & 63] : "=")
                + (i+2 < bytes.length ? chars[group & 63] : "=")
        }
        return result
    }

    // Only four local, non-musical effects can be requested. A sender cannot
    // supply sample data, a path, a URL, playback volume or a duration.
    function synthesize(name) {
        const index = ["pop", "boom", "crunch", "applause"].indexOf(name)
        if (index < 0)
            return ""
        const rate = 16000
        const count = [2240, 8480, 4800, 12800][index]
        const bytes = new Uint8Array(44 + count * 2)
        const wav = new DataView(bytes.buffer)
        function tag(at, text) {
            for (let j = 0; j < text.length; ++j)
                bytes[at+j] = text.charCodeAt(j)
        }
        tag(0, "RIFF")
        wav.setUint32(4, bytes.length - 8, true)
        tag(8, "WAVEfmt ")
        wav.setUint32(16, 16, true)
        wav.setUint16(20, 1, true)
        wav.setUint16(22, 1, true)
        wav.setUint32(24, rate, true)
        wav.setUint32(28, rate * 2, true)
        wav.setUint16(32, 2, true)
        wav.setUint16(34, 16, true)
        tag(36, "data")
        wav.setUint32(40, count * 2, true)
        let low = 0, burst = 0
        for (let i = 0; i < count; ++i) {
            const t = i / rate
            const noise = Math.random() * 2 - 1
            low += (noise - low) * (index === 1 ? 0.05 : 0.6)
            let value
            if (index === 0) {
                value = Math.sin(6.2831853 * (310*t + 2450*t*t)) * Math.exp(-32*t)
            } else if (index === 1) {
                value = (low * 2 + 0.55 * Math.sin(6.2831853 * (100*t - 65*t*t))) * Math.exp(-7*t)
            } else if (index === 2) {
                burst = Math.random() < 0.005 ? 1 : burst * 0.984
                value = noise * burst * (1 - i / count)
            } else {
                burst = Math.random() < 0.009 ? 1 : burst * 0.988
                value = (noise - low * 0.6) * (0.35 + burst) * Math.sin(Math.PI * i / count)
            }
            const fade = Math.min(1, i / 40, (count - i) / 80)
            wav.setInt16(44 + 2*i, Math.round(Math.max(-1, Math.min(1, value)) * fade * 26000), true)
        }
        return "data:audio/wav;base64," + base64(bytes)
    }
}
