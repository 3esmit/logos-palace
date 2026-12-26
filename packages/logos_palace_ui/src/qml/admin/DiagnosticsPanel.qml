import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../room"
import "../components"

ColumnLayout {
    id: diagnostics
    required property Item app
    objectName: "palaceDiagnosticsPanel"

    property string diagnosticSourceCid: ""
    property string diagnosticDerivativeCid: ""
    property string diagnosticByteLength: ""
    property string diagnosticContentSha256: ""
    property string diagnosticWidth: "1600"
    property string diagnosticHeight: "900"
    property bool rawAssetDetailsOpen: false

    spacing: 3

    Text {
        text: "Diagnostics"
        color: "#20243b"
        font.bold: true
        font.pixelSize: 13
    }
    Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        text: "LEZ: " + app.lezState
            + "\nStorage: " + app.storageStatus
            + "\nDelivery: " + app.deliveryStatus
            + "\nRecovery: " + app.syncHealth
        color: "#555c76"
        elide: Text.ElideRight
        wrapMode: Text.Wrap
        font.pixelSize: 9
    }
    ClassicButton {
        objectName: "palaceDiagnosticsToggleRawAssets"
        Layout.fillWidth: true
        text: rawAssetDetailsOpen
            ? "Hide raw asset details" : "Show raw asset details"
        onClicked: diagnostics.rawAssetDetailsOpen =
            !diagnostics.rawAssetDetailsOpen
    }
    Text {
        objectName: "palaceDiagnosticsRawAssets"
        Layout.fillWidth: true
        visible: diagnostics.rawAssetDetailsOpen
        textFormat: Text.PlainText
        text: "Asset records: " + app.assetAuthoringState
        color: "#555c76"
        wrapMode: Text.Wrap
        font.pixelSize: 8
    }
    ClassicButton {
        objectName: "palaceAdminVerifyStorageRetention"
        Layout.fillWidth: true
        text: "Verify retained content"
        enabled: app.ready
        onClicked: app.storageVerifyRetention()
    }
    Text {
        Layout.fillWidth: true
        text: "Missing-content check"
        color: "#555c76"
        font.pixelSize: 10
    }
    TextField {
        objectName: "palaceStorageDiagnosticSourceCid"
        Layout.fillWidth: true
        placeholderText: "source CID"
        text: diagnostics.diagnosticSourceCid
        onTextEdited: diagnostics.diagnosticSourceCid = text
    }
    TextField {
        objectName: "palaceStorageDiagnosticDerivativeCid"
        Layout.fillWidth: true
        placeholderText: "derivative CID"
        text: diagnostics.diagnosticDerivativeCid
        onTextEdited: diagnostics.diagnosticDerivativeCid = text
    }
    RowLayout {
        Layout.fillWidth: true
        TextField {
            objectName: "palaceStorageDiagnosticByteLength"
            Layout.fillWidth: true
            placeholderText: "bytes"
            text: diagnostics.diagnosticByteLength
            onTextEdited: diagnostics.diagnosticByteLength = text
        }
        TextField {
            objectName: "palaceStorageDiagnosticContentSha256"
            Layout.fillWidth: true
            placeholderText: "content SHA-256"
            text: diagnostics.diagnosticContentSha256
            onTextEdited: diagnostics.diagnosticContentSha256 = text
        }
    }
    RowLayout {
        Layout.fillWidth: true
        TextField {
            objectName: "palaceStorageDiagnosticWidth"
            Layout.fillWidth: true
            placeholderText: "width"
            text: diagnostics.diagnosticWidth
            onTextEdited: diagnostics.diagnosticWidth = text
        }
        TextField {
            objectName: "palaceStorageDiagnosticHeight"
            Layout.fillWidth: true
            placeholderText: "height"
            text: diagnostics.diagnosticHeight
            onTextEdited: diagnostics.diagnosticHeight = text
        }
    }
    RowLayout {
        Layout.fillWidth: true
        ClassicButton {
            objectName: "palaceStorageDiagnosticStatus"
            Layout.fillWidth: true
            text: "Check missing object"
            enabled: app.ready && diagnostics.diagnosticDerivativeCid.length > 0
            onClicked: app.storageAssetStatus(
                diagnostics.diagnosticDerivativeCid)
        }
        ClassicButton {
            objectName: "palaceStorageDiagnosticFetch"
            Layout.fillWidth: true
            text: "Fetch missing object"
            enabled: app.ready
                && diagnostics.diagnosticSourceCid.length > 0
                && diagnostics.diagnosticDerivativeCid.length > 0
                && diagnostics.diagnosticByteLength.length > 0
                && diagnostics.diagnosticContentSha256.length > 0
            onClicked: app.storageFetchPng(
                diagnostics.diagnosticSourceCid,
                diagnostics.diagnosticDerivativeCid,
                Number(diagnostics.diagnosticByteLength),
                diagnostics.diagnosticContentSha256,
                Number(diagnostics.diagnosticWidth),
                Number(diagnostics.diagnosticHeight))
        }
    }
    AsyncActionState {
        Layout.fillWidth: true
        receipt: app.lastActionReceipt
    }
}
