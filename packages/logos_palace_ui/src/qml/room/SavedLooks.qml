pragma ComponentBehavior: Bound

import QtQuick

Column {
    id: looks

    required property Item app
    required property Item facePicker
    property var slots: [null, null, null, null]
    property int selectedIndex: 0
    readonly property var selected: slots[selectedIndex]
    readonly property string ownerScope: app.palaceId.length > 0
        && app.localUserId.length > 0 && app.localUserId !== "none"
        ? app.palaceId + "/" + app.localUserId : ""
    readonly property bool canSave: !!ownerScope && app.roomUsable
        && app.localParticipant.userId === app.localUserId
    readonly property var verifiedProp: app.activePropAsset
    readonly property bool hasVerifiedProp: verifiedProp.available === true
        && /^[0-9a-f]{64}$/.test(String(verifiedProp.handle))
        && typeof verifiedProp.propId === "string" && verifiedProp.propId.length > 0
    spacing: 5

    onOwnerScopeChanged: {
        slots = [null, null, null, null]
        selectedIndex = 0
    }

    function setSlot(value) {
        const updated = slots.slice()
        updated[selectedIndex] = value
        slots = updated
    }

    function save() {
        if (!canSave)
            return
        const worn = hasVerifiedProp && app.localWornPropId === verifiedProp.propId
        setSlot({
            face: facePicker.faces.includes(facePicker.currentFace) ? facePicker.currentFace : "happy",
            color: facePicker.colors.includes(facePicker.currentColor) ? facePicker.currentColor : "yellow",
            propId: worn ? verifiedProp.propId : "",
            handle: worn ? verifiedProp.handle : ""
        })
    }

    function matchesProp(look) {
        return hasVerifiedProp && look.propId === verifiedProp.propId
            && look.handle === verifiedProp.handle
    }

    function wear(index) {
        const look = slots[index]
        if (!look || !ownerScope || !app.roomShortcutsEnabled)
            return
        selectedIndex = index
        facePicker.choose(look.face, look.color, function() {
            if (slots[index] !== look || !app.roomShortcutsEnabled)
                return
            const current = app.localWornPropId
            if (!look.propId && current)
                app.removeProp(current)
            else if (matchesProp(look) && current !== look.propId)
                app.wearProp(look.propId)
        })
    }

    Rectangle {
        width: parent.width
        height: 1
        color: "#dfe2ee"
    }

    Text {
        width: parent.width
        text: "Session looks  ·  Ctrl+1–4"
        font.pixelSize: 12
        font.bold: true
        color: "#20243b"
    }
    Row {
        spacing: 4
        Repeater {
            model: looks.slots.length
            delegate: ClassicButton {
                id: slot
                required property int index
                readonly property var look: looks.slots[index]
                objectName: "palaceLookSlot-" + (index + 1)
                width: Math.max(0, Math.floor((looks.width - 12) / 4))
                height: 28
                text: String(index + 1) + (look ? " •" : "")
                hint: "Look " + (index + 1) + (look ? ", saved" : ", empty")
                checked: looks.selectedIndex === index
                onClicked: looks.selectedIndex = index
                Shortcut {
                    sequence: "Ctrl+" + (slot.index + 1)
                    enabled: !!slot.look && looks.app.roomShortcutsEnabled
                    onActivated: looks.wear(slot.index)
                }
            }
        }
    }
    Text {
        width: parent.width
        objectName: "palaceLookDetails"
        text: looks.selected ? looks.selected.face + " · " + looks.selected.color
            + (looks.selected.propId ? (looks.matchesProp(looks.selected)
                                        ? " · With prop" : " · Prop unavailable")
                                      : " · Face only") : "Empty slot"
        elide: Text.ElideRight
        font.pixelSize: 11
        color: "#626980"
    }
    Row {
        spacing: 4
        ClassicButton {
            objectName: "palaceSaveLook"
            width: Math.max(0, Math.floor((looks.width - 8) / 3))
            height: 28
            text: "Save"
            hint: "Save the current appearance in this slot"
            enabled: looks.canSave
            onClicked: looks.save()
        }
        ClassicButton {
            objectName: "palaceWearLook"
            primary: true
            width: Math.max(0, Math.floor((looks.width - 8) / 3))
            height: 28
            text: "Wear"
            hint: "Wear the saved look"
            enabled: !!looks.selected && looks.app.roomShortcutsEnabled
            onClicked: looks.wear(looks.selectedIndex)
        }
        ClassicButton {
            objectName: "palaceForgetLook"
            width: Math.max(0, Math.floor((looks.width - 8) / 3))
            height: 28
            text: "Forget"
            hint: "Forget the saved look"
            enabled: !!looks.selected
            onClicked: looks.setSlot(null)
        }
    }
}
