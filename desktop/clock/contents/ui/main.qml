import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.calendar as Calendar
import org.denchu

// The date and time at the end of the bar. A click opens a calendar.
PlasmoidItem {
    id: root

    preferredRepresentation: compactRepresentation
    toolTipMainText: Wire.time(Wire.now)
    toolTipSubText: Qt.formatDate(Wire.now, Locale.LongFormat)

    compactRepresentation: Item {
        id: clock

        readonly property real unit: height / 48   // everything grows with the bar, which is 48 high by default
        readonly property real wantedWidth: texts.width + 34 * unit
        Layout.minimumWidth: wantedWidth
        Layout.preferredWidth: wantedWidth
        Layout.maximumWidth: wantedWidth
        Layout.minimumHeight: 20

        Row {
            id: texts
            anchors.centerIn: parent
            spacing: 11 * clock.unit

            Text {
                anchors.baseline: time.baseline
                text: Qt.formatDate(Wire.now, "ddd d MMM")
                font.family: Wire.gothic
                font.pixelSize: 14 * clock.unit
                color: Wire.bone
                opacity: 0.72
            }
            Text {
                id: time
                text: Wire.time(Wire.now)
                font.family: Wire.display
                font.pixelSize: 23 * clock.unit
                color: Wire.enamel
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Item {
        Layout.preferredWidth: 420
        Layout.preferredHeight: 460
        Layout.minimumWidth: 360
        Layout.minimumHeight: 400

        Text {
            id: bigTime
            anchors.left: parent.left
            anchors.leftMargin: 20
            anchors.top: parent.top
            anchors.topMargin: 6
            text: Wire.time(Wire.now)
            font.family: Wire.display
            font.pixelSize: 54
            color: Kirigami.Theme.textColor
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.bottom: bigTime.bottom
            anchors.bottomMargin: 12
            horizontalAlignment: Text.AlignRight
            text: Qt.formatDate(Wire.now, "dddd\nd MMMM")
            font.family: Wire.gothic
            font.pixelSize: 13
            color: Kirigami.Theme.textColor
        }
        Rectangle {
            id: rule
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: bigTime.bottom
            anchors.margins: 18
            anchors.topMargin: 2
            height: 3
            color: Kirigami.Theme.textColor
        }
        Calendar.MonthView {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: rule.bottom
            anchors.bottom: parent.bottom
            anchors.margins: 14
            today: Wire.now
            showWeekNumbers: false
            borderOpacity: 0.2
        }
    }
}
