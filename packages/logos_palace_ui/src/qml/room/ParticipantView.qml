import QtQuick

Item {
    id: participantView

    required property Item app
    required property var participant
    required property int participantIndex
    required property int participantCount

    objectName: "palaceParticipant"
    width: 94
    height: 116

    property string participantUserId: String(participant.userId || "")
    property string participantDisplayName:
        String(participant.displayName || participantUserId)
    property real participantMotionX:
        participant.x === null || participant.x === undefined
            ? -1 : Number(participant.x)
    property real participantMotionY:
        participant.y === null || participant.y === undefined
            ? -1 : Number(participant.y)
    readonly property var position: app.displayedPositions[participantUserId] || participant
    property real layoutMotionX: app.protocolCoordinate(
        position.x, participantIndex, participantCount)
    property real layoutMotionY: app.protocolCoordinate(
        position.y, participantCount - participantIndex - 1,
        participantCount)
    property string participantSpeech: String(participant.speech || "")
    property var participantPropList: Array.isArray(participant.props)
        ? participant.props : []

    readonly property bool isSelf: participantUserId === app.localUserId
    readonly property bool selected: participantUserId.length > 0
        && app.selectedModerationUserId === participantUserId
    readonly property bool whisperTarget: app.whisperOpen === true && app.whisperPeerId === participantUserId
    opacity: app.whisperOpen && app.whisperPeerId && !isSelf && !whisperTarget ? 0.52 : 1
    z: bubble.visible ? 2 : (selected ? 1 : 0)
    x: app.roomX(layoutMotionX) - width / 2
    y: app.roomY(layoutMotionY) - height / 2

    Behavior on x {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutQuad
        }
    }
    Behavior on y {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutQuad
        }
    }

    SpeechBubble {
        id: bubble
        participantUserId: participantView.participantUserId
        speechId: String(participantView.participant.speechId || participantView.participantSpeech)
        firstSeen: participantView.position.firstSeen || 0
        clock: participantView.position.clock || null
        muted: participantView.app.mutedUserIds.includes(participantView.participantUserId)
        text: participantView.participantSpeech
        textSize: Number(participantView.app.balloonTextSize) || 14
        speed: String(participantView.app.balloonSpeed || "normal")
        tinted: participantView.app.tintBalloons === true
        faceFill: remoteAvatar.fill
        canvasWidth: participantView.parent.width
        canvasHeight: participantView.parent.height
        centerX: participantView.x + participantView.width / 2
        centerY: participantView.y + participantView.height / 2
        z: 4
    }

    Rectangle {
        anchors.centerIn: remoteAvatar
        width: remoteAvatar.width + 9
        height: width
        radius: width / 2
        border.width: 2
        color: "transparent"
        border.color: participantView.isSelf ? "white" : "#76d7ff"
        visible: participantView.selected || participantView.isSelf || participantView.whisperTarget
    }

    Roundhead {
        id: remoteAvatar
        objectName: "palaceRoundhead"
        anchors.centerIn: parent
        width: 48
        height: 48
        expression: String(participantView.participant.face || "happy")
        faceColor: String(participantView.participant.faceColor || "yellow")
    }

    AvatarArt {
        objectName: "palaceAvatarArt"
        anchors.horizontalCenter: remoteAvatar.horizontalCenter
        y: remoteAvatar.y - 9
        width: 64
        height: 76
        layers: participantView.participant.avatarLayers || ({})
        hiddenLayers: participantView.participant.hiddenLayers || []
    }

    MouseArea {
        objectName: "palaceParticipantSelect"
        anchors.fill: remoteAvatar
        enabled: participantView.participantUserId.length > 0
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            if (participantView.isSelf) {
                participantView.app.faceOpen = !participantView.app.faceOpen
            } else if (mouse.button === Qt.RightButton) {
                participantView.app.selectedModerationUserId = participantView.participantUserId
                participantView.app.userListOpen = true
            } else {
                participantView.app.selectedModerationUserId = participantView.selected
                    ? "" : participantView.participantUserId
                if (participantView.whisperTarget)
                    participantView.app.whisperOpen = false
                else
                    participantView.app.openWhisper(participantView.participantUserId)
            }
        }
    }

    Item {
        id: wornProp
        objectName: "palaceWornProp"
        property string participantUserId: participantView.participantUserId
        property var activeProp: participantView.app.activePropAsset
        property string propId: activeProp.available === true
            ? String(activeProp.propId)
            : (participantView.participantPropList.length > 0
               ? String(participantView.participantPropList[0]) : "")
        property string assetHandle: activeProp.available === true
            ? String(activeProp.handle) : ""
        property bool assetAvailable: activeProp.available === true
            && assetHandle.length === 64
        property real sourceWidth: assetAvailable
            ? Number(activeProp.width) : 42
        property real sourceHeight: assetAvailable
            ? Number(activeProp.height) : 18
        property real renderScale: assetAvailable
            ? Math.min(1, 72 / Math.max(1, sourceWidth),
                       72 / Math.max(1, sourceHeight)) : 1
        property real targetX: String(activeProp.layer) === "hand"
            ? remoteAvatar.x + remoteAvatar.width
            : (String(activeProp.layer) === "back"
               ? remoteAvatar.x
               : remoteAvatar.x + remoteAvatar.width / 2)
        property real targetY: String(activeProp.layer) === "head"
            ? remoteAvatar.y + 8
            : (String(activeProp.layer) === "body"
               ? remoteAvatar.y + remoteAvatar.height / 2
               : remoteAvatar.y + remoteAvatar.height * 0.62)
        property string renderState: assetAvailable
            ? "verified-image" : "asset-pending"

        x: assetAvailable
            ? targetX - Number(activeProp.anchorX) * renderScale
            : remoteAvatar.x + (remoteAvatar.width - width) / 2
        y: assetAvailable
            ? targetY - Number(activeProp.anchorY) * renderScale
            : remoteAvatar.y - height + 8
        width: sourceWidth * renderScale
        height: sourceHeight * renderScale
        visible: participantView.participantPropList.indexOf(propId) !== -1
        z: assetAvailable && String(activeProp.layer) === "back" ? -1 : 1

        Image {
            anchors.fill: parent
            visible: wornProp.assetAvailable
            source: visible ? "image://basecamp-verified/" + wornProp.assetHandle : ""
            fillMode: Image.Stretch
            asynchronous: false
            smooth: true
        }
        Rectangle {
            anchors.fill: parent
            visible: !wornProp.assetAvailable
            radius: 4
            color: "#3b342cdd"
            border.color: "#f3c36b"
            Text {
                anchors.centerIn: parent
                text: "asset pending"
                color: "#fff2cf"
                font.pixelSize: 7
            }
        }
    }

    Rectangle {
        objectName: "palaceNameTag"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: remoteAvatar.bottom
        anchors.topMargin: participantView.participant.avatarLayers?.body
            && !(participantView.participant.hiddenLayers || []).includes("body") ? 20 : 5
        width: Math.min(134, participantName.implicitWidth + 16)
        height: 22
        radius: 3
        color: participantView.isSelf ? "#eb183c70" : "#e0121926"
        visible: participantView.app.showNames
        z: 2
        Text {
            id: participantName
            anchors.centerIn: parent
            width: parent.width - 12
            text: participantView.participantDisplayName + (participantView.isSelf ? " (you)" : "")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            color: "white"
            font.pixelSize: 12
            font.bold: true
        }
    }
}
