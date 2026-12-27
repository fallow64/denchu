import QtQuick
import org.kde.kirigami as Kirigami

// Previous, pause and next. For the bar, the popup above it and the lock screen.
Row {
    id: buttons

    required property NowPlaying music
    property real buttonWidth: 26
    property real buttonHeight: 26
    property real iconSize: 18

    component MusicButton: MouseArea {
        id: button
        property string icon
        property string description

        width: buttons.buttonWidth
        height: buttons.buttonHeight
        hoverEnabled: true
        opacity: !enabled ? 0.3 : containsMouse ? 1 : 0.75
        Accessible.role: Accessible.Button
        Accessible.name: description

        Kirigami.Icon {
            anchors.centerIn: parent
            width: buttons.iconSize
            height: width
            roundToIconSize: false
            source: button.icon
            isMask: true
            color: Wire.enamel
        }
    }

    MusicButton {
        icon: "media-skip-backward-symbolic"
        description: "Previous track"
        enabled: buttons.music.player?.canGoPrevious ?? false
        onClicked: buttons.music.player.Previous()
    }
    MusicButton {
        icon: buttons.music.isPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
        description: buttons.music.isPlaying ? "Pause" : "Play"
        enabled: buttons.music.hasMusic
        onClicked: buttons.music.player.PlayPause()
    }
    MusicButton {
        icon: "media-skip-forward-symbolic"
        description: "Next track"
        enabled: buttons.music.player?.canGoNext ?? false
        onClicked: buttons.music.player.Next()
    }
}
