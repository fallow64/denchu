import QtQuick
import org.kde.plasma.plasmoid
import org.denchu

// What is playing, at the right end of the bar: title and artist, then previous, pause and next. A click on the title opens
// MusicPopup.qml. Without music it takes no space.
Item {
    id: player

    property real unit: 1
    property real widest: 320 * unit
    property real wireY: height - 7 * unit

    visible: music.hasMusic
    width: visible ? name.x + name.width + 8 * unit + buttons.width + 6 * unit : 0
    onVisibleChanged: if (!visible) popup.visible = false

    NowPlaying {
        id: music
    }

    MusicButtons {
        id: buttons   // at the right end, so that they stay in place when the title changes
        anchors.right: parent.right
        anchors.rightMargin: 6 * player.unit
        music: music
        buttonWidth: 26 * player.unit
        buttonHeight: player.wireY
        iconSize: 18 * player.unit
    }

    Text {
        id: name
        x: 14 * player.unit
        width: Math.min(implicitWidth, player.widest - x - buttons.width - 14 * player.unit)
        height: player.wireY
        verticalAlignment: Text.AlignVCenter
        text: music.artist ? music.title + " – " + music.artist : music.title
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.family: Wire.sans
        font.pixelSize: 14 * player.unit
        color: Wire.enamel
        opacity: music.isPlaying || titleMouse.containsMouse ? 1 : 0.6

        MouseArea {
            id: titleMouse
            property bool wasOpen: false   // the press itself already closes an open popup

            anchors.fill: parent
            hoverEnabled: true
            onPressed: wasOpen = popup.visible || popup.justClosed
            onClicked: popup.visible = !wasOpen
        }
    }

    MusicPopup {
        id: popup
        music: music
        visualParent: name
        location: Plasmoid.location
    }
}
