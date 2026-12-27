import QtQuick
import org.denchu

// KRunner supplies the current bindings as text, for example "Alt+F4, Meta+C".
Row {
    id: keys

    required property string shortcuts
    required property bool selected

    spacing: 8
    Repeater {
        model: keys.shortcuts ? keys.shortcuts.split(", ") : []

        Row {
            required property int index
            required property string modelData

            spacing: 4
            Text {
                visible: parent.index > 0
                height: 24
                rightPadding: 4
                verticalAlignment: Text.AlignVCenter
                text: "or"
                font.family: Wire.sans
                font.pixelSize: 12
                color: Wire.bone
            }
            Repeater {
                // Keep a final plus sign as a key in its own right (Meta++).
                model: parent.modelData.split(/\+(?=.)/)

                Rectangle {
                    required property string modelData
                    width: Math.max(24, Math.ceil(label.implicitWidth) + 14)
                    height: 24
                    radius: 4
                    color: keys.selected ? Wire.enamel : "#2f2d38"
                    border.color: Qt.alpha(Wire.enamel, 0.18)

                    Text {
                        id: label
                        anchors.centerIn: parent
                        text: parent.modelData
                        textFormat: Text.PlainText
                        font.family: Wire.display
                        font.pixelSize: 13
                        color: keys.selected ? Wire.ink : Wire.enamel
                    }
                }
            }
        }
    }
}
