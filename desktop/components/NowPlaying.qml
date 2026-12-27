import org.kde.plasma.private.mpris as Mpris

// What is playing right now, in whichever player was used last: Spotify, a browser, VLC and so on.
Mpris.Mpris2Model {
    readonly property var player: currentPlayer
    readonly property bool isPlaying: player?.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool isPaused: player?.playbackStatus === Mpris.PlaybackStatus.Paused
    readonly property bool hasMusic: title !== "" && (isPlaying || isPaused)

    readonly property string title: player?.track ?? ""
    readonly property string artist: player?.artist ?? ""
    readonly property string album: player?.album ?? ""
    readonly property string cover: player?.artUrl ?? ""
}
