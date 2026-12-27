import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.denchu

// The left end of the bar: the "Apps" button, which opens the app menu (AppMenu.qml), and the numbers of the desktops.
PlasmoidItem {
    id: root

    Plasmoid.icon: "applications-all"
    toolTipMainText: ""
    toolTipSubText: ""
    hideOnWindowDeactivate: true
    preferredRepresentation: compactRepresentation
    onExpandedChanged: Wire.open = root.expanded

    fullRepresentation: AppMenu {
        applet: root
    }

    compactRepresentation: Item {
        readonly property real wantedWidth: row.width + 14
        Layout.minimumWidth: wantedWidth
        Layout.preferredWidth: wantedWidth
        Layout.maximumWidth: wantedWidth
        Layout.minimumHeight: 20

        Row {
            id: row
            height: parent.height

            Rectangle {
                width: label.width + 36
                height: parent.height
                color: Wire.open ? Wire.blood : appsMouse.containsMouse ? "#24222c" : "transparent"

                Behavior on color {
                    ColorAnimation {
                        duration: 140
                    }
                }
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: "Apps"
                    font.family: Wire.display
                    font.pixelSize: 17
                    color: Wire.enamel
                }
                PlasmaCore.ToolTipArea {
                    anchors.fill: parent
                    active: !root.expanded
                    location: Plasmoid.location
                    mainText: "Apps and search"
                    subText: "Super (or Caps Lock), then just type"
                }
                MouseArea {
                    id: appsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.expanded = !root.expanded
                }
            }

            Rectangle {   // a thin line between the button and the numbers
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 18
                color: "#3a3844"
            }
            Item {
                width: 8
                height: 1
            }

            Repeater {
                model: Math.min(9, Wire.desktops)

                DesktopNumber {
                    height: row.height
                }
            }
        }
    }
}
