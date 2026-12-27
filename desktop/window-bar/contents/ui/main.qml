import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import org.denchu

// The windows in the bar: pinned apps and what is open on this desktop.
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
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        filterByVirtualDesktop: true
        virtualDesktop: virtualDesktops.currentDesktop
        filterByActivity: true
        activity: activityInfo.currentActivity

        Component.onCompleted: launcherList = Plasmoid.configuration.launchers
        onLauncherListChanged: {
            const isStillLoading = !launcherList.length && !Plasmoid.configuration.launchers.length;
            if (!isStillLoading)
                Plasmoid.configuration.launchers = launcherList;
        }
    }
    Connections {   // layout.js sets them when the bar is already there
        target: Plasmoid.configuration
        function onLaunchersChanged() {
            tasksModel.launcherList = Plasmoid.configuration.launchers;
        }
    }
    TaskMenu {
        id: taskMenu
        tasks: tasksModel
        desktopInfo: virtualDesktops
    }

    fullRepresentation: Item {
        id: bar

        Layout.fillWidth: true
        Layout.minimumWidth: 160
        Layout.minimumHeight: 20

        readonly property real unit: height / 48   // everything grows with the bar, which is 48 high by default

        property Item activeTask: null
        property Item lastActiveTask: null   // the wire stays bent at this one while it springs back
        onActiveTaskChanged: if (activeTask) lastActiveTask = activeTask

        // Counted by hand, because a Repeater does not say how many of its items are windows.
        property int windowCount: 0
        function countWindows() {
            let count = 0;
            for (let i = 0; i < buttons.count; i++) {
                if (buttons.itemAt(i)?.isWindow)
                    count++;
            }
            windowCount = count;
        }

        // All windows get narrower together before anything runs out of the bar, and if that is not enough, the icons too.
        readonly property real roomForButtons: width - music.width - 2 * row.x
        readonly property real iconWidth: Math.min(48 * unit, roomForButtons / Math.max(1, buttons.count))
        readonly property real widestWindow: 230 * unit
        readonly property real windowWidth: {
            if (!windowCount)
                return widestWindow;
            const available = roomForButtons - (buttons.count - windowCount) * iconWidth;
            return Math.max(iconWidth, Math.min(widestWindow, available / windowCount));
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
                onCountChanged: bar.countWindows()

                TaskButton {
                    id: button
                    height: row.height
                    unit: bar.unit
                    tasks: tasksModel
                    menu: taskMenu
                    iconWidth: bar.iconWidth
                    windowWidth: bar.windowWidth
                    wireY: wire.restingY

                    onIsWindowChanged: bar.countWindows()
                    onIsActiveChanged: updateActive()
                    Component.onCompleted: updateActive()
                    Component.onDestruction: {
                        if (bar.activeTask === button)
                            bar.activeTask = null;
                        if (bar.lastActiveTask === button)
                            bar.lastActiveTask = null;
                    }
                    onScrolled: step => bar.activateNeighbour(index, step)

                    function updateActive() {
                        if (isActive)
                            bar.activeTask = button;
                        else if (bar.activeTask === button)
                            bar.activeTask = null;
                    }
                }
            }
        }

        // the next (step 1) or previous (step -1) window, skipping pinned apps that are not open
        function activateNeighbour(index, step) {
            const count = buttons.count;
            for (let i = 1; i <= count; i++) {
                const candidate = (index + i * step + i * count) % count;
                if (buttons.itemAt(candidate).isWindow) {
                    tasksModel.requestActivate(tasksModel.makeModelIndex(candidate));
                    return;
                }
            }
        }
    }
}
