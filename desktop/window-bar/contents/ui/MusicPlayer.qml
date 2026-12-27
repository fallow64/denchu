import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.mpris as Mpris
import org.denchu

// What is playing, at the right end of the bar: title and artist, then previous, pause and next.
// Works with everything that Plasma can control: Spotify, browsers, VLC and so on. Without music it takes no space.
Item {
    id: music

    property real unit: 1
    property real widest: 320 * unit
    property real wireY: height - 7 * unit

    readonly property var player: players.currentPlayer
    readonly property bool isPlaying: player?.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool isPaused: player?.playbackStatus === Mpris.PlaybackStatus.Paused
    readonly property string title: player?.track ?? ""
    readonly property string artist: player?.artist ?? ""

    visible: title !== "" && (isPlaying || isPaused)
    width: visible ? name.x + name.width + 8 * unit + buttons.width + 6 * unit : 0

    Mpris.Mpris2Model {
        id: players
    }

    component PlayerButton: MouseArea {
        id: button
        property string icon
        property string description

        width: 26 * music.unit
        height: music.wireY
        hoverEnabled: true
        opacity: !enabled ? 0.3 : containsMouse ? 1 : 0.75

        Kirigami.Icon {
            anchors.centerIn: parent
            width: 18 * music.unit
            height: width
            roundToIconSize: false
            source: button.icon
        }
        PlasmaCore.ToolTipArea {
            anchors.fill: parent
            location: Plasmoid.location
            mainText: button.description
        }
    }

    Row {
        id: buttons   // at the right end, so that they stay in place when the title changes
        anchors.right: parent.right
        anchors.rightMargin: 6 * music.unit

        PlayerButton {
            icon: "media-skip-backward-symbolic"
            description: "Previous track"
            enabled: music.player?.canGoPrevious ?? false
            onClicked: music.player.Previous()
        }
        PlayerButton {
            icon: music.isPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
            description: music.isPlaying ? "Pause" : "Play"
            onClicked: music.player.PlayPause()
        }
        PlayerButton {
            icon: "media-skip-forward-symbolic"
            description: "Next track"
            enabled: music.player?.canGoNext ?? false
            onClicked: music.player.Next()
        }
    }

    Text {
        id: name
        x: 14 * music.unit
        width: Math.min(implicitWidth, music.widest - x - buttons.width - 14 * music.unit)
        height: music.wireY
        verticalAlignment: Text.AlignVCenter
        text: music.artist ? music.title + " – " + music.artist : music.title
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.family: Wire.gothic
        font.pixelSize: 14 * music.unit
        color: Wire.enamel
        opacity: music.isPlaying ? 1 : 0.6

        PlasmaCore.ToolTipArea {
            anchors.fill: parent
            location: Plasmoid.location
            mainText: music.title
            subText: music.artist
        }
        MouseArea {
            anchors.fill: parent
            onClicked: if (music.player.canRaise) music.player.Raise()   // shows the player's window
        }
    }
}
