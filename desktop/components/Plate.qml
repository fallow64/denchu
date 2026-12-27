import QtQuick

// A small enamelled sign with a hard shadow.
Item {
    id: plate

    property color face: Wire.enamel
    property color rim: "#8b8c96"
    default property alias content: inside.data

    Rectangle {
        x: 2
        y: 3
        width: parent.width
        height: parent.height
        radius: 2
        color: "black"
        opacity: 0.6
    }

    Rectangle {
        anchors.fill: parent
        radius: 2
        color: plate.face
        border.color: plate.rim
        border.width: 1.4

        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: 1
            color: "transparent"
            border.color: Qt.alpha(plate.rim, 0.28)
            border.width: 1
        }
        Item {
            id: inside
            anchors.fill: parent
        }
    }
}
