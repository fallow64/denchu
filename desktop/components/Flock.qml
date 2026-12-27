import QtQuick

// A bird for every letter of a password. Birds that are still in the air keep flying when the next letter comes.
Item {
    id: flock

    required property var town
    property int count: 0
    property real scatter: 0      // 0 = sitting, 1.6 = out of the picture

    signal gone

    function scare() {
        flyAway.restart();
    }

    onCountChanged: {
        while (birds.count > count)
            birds.remove(birds.count - 1);
        while (birds.count < count)
            birds.append({});
    }

    ListModel {
        id: birds
    }

    SequentialAnimation {
        id: flyAway

        NumberAnimation {
            target: flock
            property: "scatter"
            from: 0
            to: 1.6
            duration: 900
            easing.type: Easing.InQuad
        }
        ScriptAction {
            script: {
                flock.gone();
                flock.scatter = 0;
            }
        }
    }

    Repeater {
        model: birds

        Crow {
            id: crow

            required property int index
            readonly property real unit: flock.town.unit

            // twelve on each wire, not quite evenly spaced
            readonly property int seatNumber: Math.max(0, index)   // the index of a bird that is being removed is -1
            readonly property int place: seatNumber % 12
            readonly property real unevenness: (seatNumber * 7) % 3 * 0.008
            readonly property point seat: flock.town.wireAt(Math.floor(seatNumber / 12) % 4, 0.13 + place * 0.068 + unevenness)

            property real landed: 0
            readonly property real toGo: 1 - landed
            readonly property int awayDirection: index % 2 ? -1 : 1

            size: 46 * unit
            mirrored: (index * 5 + 2) % 7 < 3
            flying: landed < 1 || flock.scatter > 0
            opacity: Math.min(1, landed * 4)
            x: seat.x - size / 2 + toGo * 260 * unit + awayDirection * flock.scatter * (900 + index * 60) * unit
            y: seat.y - size - toGo * 150 * unit - flock.scatter * (500 + (index % 4) * 130) * unit

            NumberAnimation on landed {
                from: 0
                to: 1
                duration: 300
                easing.type: Easing.OutQuad
            }
        }
    }
}
