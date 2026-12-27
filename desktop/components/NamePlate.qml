import QtQuick

// The sign on the big pole that says who is logging in. For the login and the lock screen, which fill the screen with it.
Plate {
    id: sign

    required property Item screen
    required property string name
    required property string message
    property bool isWarning: false

    readonly property real unit: screen.height / 1080
    readonly property rect crop: Wire.cropFor(screen.width, screen.height)

    x: (0.872 - crop.x) / crop.width * screen.width - width / 2
    y: Math.min((0.655 - crop.y) / crop.height * screen.height, screen.height - height - 20 * unit)     // very wide screens
    width: 176 * unit
    height: 84 * unit
    face: Wire.plate
    rim: "#e9eee8"

    Column {
        anchors.centerIn: parent
        spacing: 4 * sign.unit

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: sign.name
            font.family: Wire.display
            font.pixelSize: 30 * sign.unit
            color: Wire.enamel
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: sign.message
            font.family: Wire.sans
            font.pixelSize: 13 * sign.unit
            color: sign.isWarning ? Wire.caution : Wire.enamel
        }
    }
}
