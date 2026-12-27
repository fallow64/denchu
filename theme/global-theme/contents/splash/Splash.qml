import QtQuick
import org.denchu

// Goes on where the login screen stopped: everything is dark, and clears up when the desktop is ready.
Rectangle {
    id: root

    property int stage: 0   // Plasma counts this up to 6 while it starts

    color: Wire.ink

    Town {
        anchors.fill: parent
        girlU: 0.40
        girlV: 1.04
        girlH: 0.62
        flood: root.stage >= 6 ? 0 : 2.6

        Behavior on flood {
            NumberAnimation {
                duration: 700
                easing.type: Easing.InOutQuad
            }
        }
    }
}
