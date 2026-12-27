import QtQuick

// The time and date on the login and the lock screen.
Column {
    id: clock

    required property Item screen
    readonly property real unit: screen.height / 1080
    readonly property color textColor: "#dfe5dc"

    x: 110 * unit
    y: screen.height * 0.425
    spacing: 2 * unit

    Text {
        text: Wire.time(Wire.now)
        font.family: Wire.display
        font.pixelSize: 118 * clock.unit
        lineHeight: 0.9
        color: clock.textColor
    }
    Text {
        text: Qt.formatDate(Wire.now, "dddd, d MMMM")
        font.family: Wire.gothic
        font.pixelSize: 20 * clock.unit
        color: clock.textColor
    }
}
