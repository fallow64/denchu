import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.denchu

// Opens above the title in the bar: the album cover, the whole title, artist and album, and where in the song it is.
PlasmaCore.Dialog {
    id: popup

    required property NowPlaying music
    readonly property var player: music.player
    readonly property bool justClosed: closing.running

    hideOnWindowDeactivate: true
    onVisibleChanged: {
        if (visible)
            player?.updatePosition();
        else
            closing.restart();
    }

    // 3:07 or 1:03:07, from microseconds
    function clock(position) {
        const seconds = Math.floor(position / 1e6);
        const hours = Math.floor(seconds / 3600);
        const minutes = Math.floor(seconds / 60) % 60;
        const twoDigits = number => String(number).padStart(2, "0");
        const end = twoDigits(seconds % 60);
        return hours ? hours + ":" + twoDigits(minutes) + ":" + end : minutes + ":" + end;
    }

    mainItem: Item {
        width: 400
        height: 140

        Timer {
            id: closing
            interval: 200
        }
        Timer {
            interval: 1000
            running: popup.visible && popup.music.isPlaying
            repeat: true
            onTriggered: popup.player?.updatePosition()   // players only tell where they are when they are asked
        }

        Rectangle {
            id: cover
            x: 6
            y: 6
            width: 120
            height: 120
            color: "#24222c"

            Kirigami.Icon {
                anchors.centerIn: parent
                width: 48
                height: 48
                visible: picture.status !== Image.Ready
                source: "audio-x-generic-symbolic"
                isMask: true
                color: Wire.bone
            }
            Image {
                id: picture
                anchors.fill: parent
                source: popup.music.cover
                sourceSize: Qt.size(240, 240)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            MouseArea {
                anchors.fill: parent
                enabled: popup.player?.canRaise ?? false
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    popup.player.Raise();
                    popup.visible = false;
                }
                PlasmaCore.ToolTipArea {
                    anchors.fill: parent
                    active: parent.enabled
                    mainText: "Show " + (popup.player?.identity ?? "")
                }
            }
        }

        Column {
            id: details
            anchors.left: cover.right
            anchors.leftMargin: 14
            anchors.right: parent.right
            anchors.rightMargin: 8
            y: 4

            component Line: Text {
                width: parent.width
                visible: text !== ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Wire.sans
                font.pixelSize: 13
                color: Wire.bone
            }
            Line {
                text: popup.music.title
                wrapMode: Text.Wrap
                maximumLineCount: 2
                font.family: Wire.display
                font.pixelSize: 16
                color: Wire.enamel
            }
            Line {
                text: popup.music.artist
            }
            Line {
                text: popup.music.album
                opacity: 0.7
            }
        }

        PlasmaComponents.Slider {
            id: slider
            readonly property real songPosition: popup.player?.position ?? 0

            anchors.left: details.left
            anchors.right: details.right
            anchors.bottom: buttons.top
            visible: to > 0   // live streams have no length
            enabled: popup.player?.canSeek ?? false
            from: 0
            to: popup.player?.length ?? 0

            onSongPositionChanged: if (!pressed) value = songPosition
            onPressedChanged: if (!pressed) popup.player.position = value
        }
        MusicButtons {
            id: buttons
            anchors.horizontalCenter: details.horizontalCenter
            anchors.bottom: cover.bottom
            music: popup.music
            buttonWidth: 36
        }

        component Time: Text {
            anchors.verticalCenter: buttons.verticalCenter
            visible: slider.visible
            font.family: Wire.sans
            font.pixelSize: 12
            color: Wire.bone
        }
        Time {
            anchors.left: details.left
            text: popup.clock(slider.value)
        }
        Time {
            anchors.right: details.right
            text: popup.clock(slider.to)
        }
    }
}
