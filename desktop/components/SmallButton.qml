import QtQuick

// "sleep", "restart" and so on, in the corner of the login and the lock screen.
Rectangle {
    id: button

    property alias text: label.text
    property real unit: 1
    signal clicked

    width: label.implicitWidth + 24 * unit
    height: 32 * unit
    color: mouse.containsMouse ? Wire.blood : Wire.ink
    border.color: "#dfe5dc"
    border.width: 1

    Text {
        id: label
        anchors.centerIn: parent
        font.family: Wire.gothic
        font.pixelSize: 13 * button.unit
        color: Wire.enamel
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: button.clicked()
    }
}
