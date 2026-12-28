import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import org.denchu

// The apps in the bar: pinned ones and what is open on this desktop. Open ones have their name beside the icon. An app is there
// once, however many windows it has.
PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktops
    }
    TaskManager.ActivityInfo {
        id: activityInfo
    }
    TaskManager.TasksModel {
        id: tasksModel
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        filterByVirtualDesktop: true
        virtualDesktop: virtualDesktops.currentDesktop
        filterByActivity: true
        activity: activityInfo.currentActivity

        launcherList: Plasmoid.configuration.launchers   // layout.js can also change them later
        onLauncherListChanged: {
            const isStillLoading = !launcherList.length && !Plasmoid.configuration.launchers.length;
            if (!isStillLoading)
                Plasmoid.configuration.launchers = launcherList;
        }
    }
    TaskMenu {
        id: taskMenu
        tasks: tasksModel
        desktopInfo: virtualDesktops
    }
    WindowPreviews {
        id: windowPreviews
        tasks: tasksModel
        menu: taskMenu
    }

    fullRepresentation: Item {
        id: bar

        Layout.fillWidth: true
        Layout.minimumWidth: 160
        Layout.minimumHeight: 20

        readonly property real unit: height / 48   // everything grows with the bar, which is 48 high by default

        property Item activeTask: null
        property Item lastActiveTask: null
        onActiveTaskChanged: if (activeTask) lastActiveTask = activeTask

        // When the bar gets full, the longest names are cut off first. If hardly anything of them would be left, there are only
        // icons, and in the end these get narrower too.
        readonly property real roomForButtons: width - music.width - 2 * row.x
        readonly property real iconWidth: Math.min(48 * unit, roomForButtons / Math.max(1, buttons.count))
        readonly property real widestEver: 260 * unit
        property real widestNamed: widestEver   // 0 for only icons
        onRoomForButtonsChanged: namesUpdate.restart()

        Timer {
            id: namesUpdate
            interval: 0   // once, after all the changes that come together
            onTriggered: bar.fitNames()
        }
        function fitNames() {
            const widths = [];
            let room = roomForButtons;
            for (let i = 0; i < buttons.count; i++) {
                const button = buttons.itemAt(i);
                if (button?.isWindow)
                    widths.push(Math.min(button.fullWidth, widestEver));
                else
                    room -= iconWidth;
            }
            widths.sort((a, b) => a - b);

            // Names that need less than an equal share leave the rest of it to the longer ones.
            let widest = widestEver;
            for (let i = 0; i < widths.length; i++) {
                const share = room / (widths.length - i);
                if (widths[i] > share) {
                    widest = share;
                    break;
                }
                room -= widths[i];
            }
            widestNamed = widest < 112 * unit ? 0 : widest;
        }

        BarWire {
            id: wire
            anchors.fill: parent
            unit: bar.unit
            sagging: bar.activeTask !== null
            weightCenter: bar.lastActiveTask ? row.x + bar.lastActiveTask.x + bar.lastActiveTask.width / 2 : 0
            weightWidth: bar.lastActiveTask ? bar.lastActiveTask.width : 28
        }

        MusicPlayer {
            id: music
            anchors.right: parent.right
            height: parent.height
            unit: bar.unit
            widest: Math.min(360 * bar.unit, bar.width * 0.35)
            wireY: wire.restingY
        }

        Row {
            id: row
            x: 12 * bar.unit
            height: parent.height

            move: Transition {
                NumberAnimation {
                    properties: "x"
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }

            Repeater {
                id: buttons
                model: tasksModel
                onCountChanged: namesUpdate.restart()

                TaskButton {
                    id: button
                    height: row.height
                    unit: bar.unit
                    tasks: tasksModel
                    menu: taskMenu
                    previews: windowPreviews
                    iconWidth: bar.iconWidth
                    widestNamed: bar.widestNamed
                    barWire: wire

                    onIsWindowChanged: namesUpdate.restart()
                    onFullWidthChanged: namesUpdate.restart()
                    onIsActiveChanged: updateActive()
                    Component.onCompleted: updateActive()
                    Component.onDestruction: {
                        if (bar.activeTask === button)
                            bar.activeTask = null;
                        if (bar.lastActiveTask === button)
                            bar.lastActiveTask = null;
                    }
                    onScrolled: step => bar.activateNeighbour(step)
                    onDragged: left => bar.moveTo(button, left)

                    function updateActive() {
                        if (isActive)
                            bar.activeTask = button;
                        else if (bar.activeTask === button)
                            bar.activeTask = null;
                    }
                }
            }
        }

        // Moves a button to the place in the row that is closest to `left`. The places come from the widths of the other buttons,
        // because on the screen these may still be sliding.
        function moveTo(button, left) {
            let closest = 0;
            let place = 0;       // how many of the other buttons are before it
            let placeLeft = 0;
            let distance = Math.abs(left);
            for (let i = 0; i < buttons.count; i++) {
                if (i === button.index)
                    continue;
                placeLeft += buttons.itemAt(i).settledWidth;
                place++;
                if (Math.abs(left - placeLeft) < distance) {
                    distance = Math.abs(left - placeLeft);
                    closest = place;
                }
            }
            if (closest !== button.index)
                tasksModel.move(button.index, closest);
        }

        // Switches to the next (step 1) or previous (step -1) window. Pinned apps that are not open are skipped.
        function activateNeighbour(step) {
            const windows = [];
            for (let i = 0; i < buttons.count; i++) {
                const button = buttons.itemAt(i);
                if (button.isGroup)
                    windows.push(...button.windows());
                else if (button.isWindow)
                    windows.push(tasksModel.makeModelIndex(i));
            }
            if (!windows.length)
                return;
            const active = windows.findIndex(window => tasksModel.data(window, TaskManager.AbstractTasksModel.IsActive));
            const start = active < 0 && step < 0 ? 0 : active;
            tasksModel.requestActivate(windows[(start + step + windows.length) % windows.length]);
        }
    }
}
