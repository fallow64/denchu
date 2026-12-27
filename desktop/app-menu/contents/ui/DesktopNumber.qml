import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.denchu

// The number of one desktop. Click to go there, or scroll to go to the next. A dash below it means that a window is open there.
Item {
    id: number

    required property int index
    required property real unit         // 1 when the bar is 48 high
    readonly property bool current: Wire.desktop === index
    readonly property int windowCount: Wire.windows[index] || 0

    width: 33 * unit

    function scroll(down) {
        const step = down ? 1 : Wire.desktops - 1;
        Wire.goTo((Wire.desktop + step) % Wire.desktops);
    }

    Rectangle {
        anchors.centerIn: parent
        width: 29 * number.unit
        height: width
        color: number.current ? Wire.enamel : mouse.containsMouse ? "#2f2d38" : "transparent"
    }
    Text {
        anchors.centerIn: parent
        text: number.index + 1
        font.family: Wire.sans
        font.pixelSize: 16 * number.unit
        font.bold: number.current
        color: number.current ? Wire.ink : Wire.bone
        opacity: number.current || number.windowCount || mouse.containsMouse ? 1 : 0.42
    }
    Rectangle {
        visible: number.windowCount > 0 && !number.current
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 + 12 * number.unit
        width: 11 * number.unit
        height: 2 * number.unit
        color: "#cc5a68"
    }

    PlasmaCore.ToolTipArea {
        anchors.fill: parent
        location: Plasmoid.location
        mainText: "Desktop " + (number.index + 1)
        subText: {
            const n = number.windowCount;
            const windows = n === 0 ? "empty" : n === 1 ? "1 window" : n + " windows";
            return windows + "\nSuper+" + (number.index + 1) + ", or scroll here";
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: Wire.goTo(number.index)
        onWheel: wheel => wheelSteps.turn(wheel)

        readonly property WheelSteps wheelSteps: WheelSteps {
            onStepped: down => number.scroll(down)
        }
    }
}
