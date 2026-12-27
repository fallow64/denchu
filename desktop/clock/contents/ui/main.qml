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
                font.family: Wire.sans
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
            anchors.topMargin: 8
            text: Wire.time(Wire.now)
            font.family: Wire.display
            font.pixelSize: 48
            color: Kirigami.Theme.textColor
        }
        Text {
            anchors.left: bigTime.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: bigTime.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: Qt.formatDate(Wire.now, "dddd\nd MMM")
            font.family: Wire.sans
            font.pixelSize: 15
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 11
            color: Kirigami.Theme.textColor
        }
        Rectangle {
            id: rule
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: bigTime.bottom
            anchors.margins: 18
            anchors.topMargin: 8
            height: 1
            color: Qt.alpha(Kirigami.Theme.textColor, 0.22)
        }
        Calendar.MonthView {
            id: calendar
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: rule.bottom
            anchors.bottom: parent.bottom
            anchors.margins: 14
            today: Wire.now
            showWeekNumbers: false
            borderOpacity: 0.2

            // The clock always shows today. The heading describes the dates in the grid.
            viewHeader.heading.text: {
                const year = calendar.selectedYear;
                if (calendar.calendarViewDisplayed === Calendar.MonthView.YearView) {
                    const decade = year - year % 10;
                    return decade + "–" + (decade + 9);
                }
                if (calendar.calendarViewDisplayed === Calendar.MonthView.MonthView)
                    return String(year);
                return calendar.selectedMonth + " " + year;
            }
            viewHeader.heading.font.family: Wire.display
            viewHeader.heading.level: 1
        }
    }
}
