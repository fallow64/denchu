import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.pipewire as PipeWire
import org.kde.taskmanager as TaskManager
import org.denchu

// The title and a live picture of one window.
//
// Click: switch to it. Middle click or the cross: close it. Right click: menu.
Rectangle {
    id: preview

    required property var info   // the window's data in the TasksModel; null for a moment when it closes
    required property var task   // its index there

    signal chosen
    signal closed
    signal menuWanted

    color: mouse.containsMouse ? Qt.alpha(Wire.bone, 0.14) : "transparent"

    TaskManager.ScreencastingRequest {
        id: screencast
        // Only while it can be seen: KWin draws the window once more for this.
        uuid: preview.Window.visibility !== Window.Hidden && !preview.info?.IsMinimized ? preview.info?.WinIdList?.[0] ?? "" : ""
    }

    Text {
        id: title
        x: 8
        y: 8
        width: closeButton.x - x - 4
        height: 20
        verticalAlignment: Text.AlignVCenter
        text: preview.info?.display || preview.info?.AppName || ""
        textFormat: Text.PlainText
        elide: Text.ElideMiddle   // windows of one app often have the same beginning or end
        font.family: Wire.sans
        font.pixelSize: 13
        color: preview.info?.IsDemandingAttention ? Wire.caution : preview.info?.IsActive ? Wire.enamel : Wire.bone
    }
    Item {
        id: picture
        x: 8
        anchors.top: title.bottom
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        width: parent.width - 16

        Kirigami.Icon {   // for minimised windows, and until the picture is there
            anchors.centerIn: parent
            width: 48
            height: 48
            source: preview.info?.decoration
            opacity: 0.6
            visible: !live.visible || !live.ready
        }
        PipeWire.PipeWireSourceItem {
            id: live
            nodeId: screencast.nodeId
            visible: nodeId > 0

            // Shrinking a whole window this much in one go would skip most of its pixels. So it is drawn larger first, at about
            // half its real size, and mipmaps halve that until it fits. Only whole halvings: anything between them is blurry.
            readonly property real fit: {
                if (streamSize.width <= 0 || streamSize.height <= 0)
                    return 1;
                return Math.min(picture.width / streamSize.width, picture.height / streamSize.height, 1);
            }
            readonly property int halvings: Math.max(0, Math.ceil(Math.log2(0.5 / fit) - 0.01))
            anchors.centerIn: parent
            width: Math.max(1, Math.round(streamSize.width * fit)) * 2 ** halvings
            height: Math.max(1, Math.round(streamSize.height * fit)) * 2 ** halvings
            scale: 1 / 2 ** halvings
            layer.enabled: true
            layer.smooth: true
            layer.mipmap: true
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: event => {
            if (event.button === Qt.RightButton)
                preview.menuWanted();
            else if (event.button === Qt.MiddleButton)
                preview.closed();
            else
                preview.chosen();
        }

        Rectangle {
            id: closeButton
            anchors.right: parent.right
            anchors.rightMargin: 4
            y: 4
            width: 28
            height: 28
            color: closeMouse.containsMouse ? Wire.blood : "transparent"

            Repeater {   // the two strips of the cross, like on the window itself
                model: [45, -45]

                Rectangle {
                    required property int modelData
                    anchors.centerIn: parent
                    width: 15
                    height: 2
                    rotation: modelData
                    antialiasing: true
                    color: closeMouse.containsMouse ? Wire.enamel : mouse.containsMouse ? Wire.caution : Wire.bone
                    opacity: mouse.containsMouse ? 1 : 0.5
                }
            }
            MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: preview.closed()
            }
        }
    }
}
