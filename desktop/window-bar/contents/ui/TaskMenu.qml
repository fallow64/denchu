import QtQuick
import org.kde.plasma.extras as Extras
import org.kde.taskmanager as TaskManager

// The right click menu of a window or pinned app.
Extras.Menu {
    id: menu

    required property var tasks          // the TasksModel
    required property var desktopInfo

    property var task                    // index in `tasks`, one that follows its window when others come and go
    property bool isWindow: false        // one window, not a group
    property int windowCount: 0
    property bool isPinned: false
    property url launcher

    function openFor(button, clickedTask, mouse) {
        const Role = TaskManager.AbstractTasksModel;
        task = clickedTask;
        const isGroup = tasks.data(task, Role.IsGroupParent) === true;
        isWindow = tasks.data(task, Role.IsWindow) === true && !isGroup;
        windowCount = isGroup ? tasks.data(task, Role.ChildCount) : isWindow ? 1 : 0;
        launcher = tasks.data(task, Role.LauncherUrlWithoutIcon) || "";
        isPinned = tasks.launcherPosition(launcher) >= 0;
        keepAbove.checked = tasks.data(task, Role.IsKeepAbove) === true;
        maximise.checked = tasks.data(task, Role.IsMaximized) === true;
        visualParent = button;
        open(mouse.x, mouse.y);
    }
    function moveToNextDesktop() {
        const desktops = desktopInfo.desktopIds;
        const next = (desktops.indexOf(desktopInfo.currentDesktop) + 1) % desktops.length;
        tasks.requestVirtualDesktops(task, [desktops[next]]);
    }

    Extras.MenuItem {
        text: "Open another"
        icon: "window-new"
        onClicked: menu.tasks.requestNewInstance(menu.task)
    }
    Extras.MenuItem {
        text: menu.isPinned ? "Unpin" : "Pin to bar"
        icon: "window-pin"
        onClicked: menu.isPinned ? menu.tasks.requestRemoveLauncher(menu.launcher) : menu.tasks.requestAddLauncher(menu.launcher)
    }
    Extras.MenuItem {
        separator: true
        visible: menu.isWindow
    }
    Extras.MenuItem {
        text: "Move to next desktop"
        icon: "go-down"
        visible: menu.isWindow
        onClicked: menu.moveToNextDesktop()
    }
    Extras.MenuItem {
        id: keepAbove
        text: "Keep above others"
        checkable: true
        visible: menu.isWindow
        onClicked: menu.tasks.requestToggleKeepAbove(menu.task)
    }
    Extras.MenuItem {
        id: maximise
        text: "Maximise"
        checkable: true
        visible: menu.isWindow
        onClicked: menu.tasks.requestToggleMaximized(menu.task)
    }
    Extras.MenuItem {
        text: "Minimise"
        icon: "window-minimize"
        visible: menu.isWindow
        onClicked: menu.tasks.requestToggleMinimized(menu.task)
    }
    Extras.MenuItem {
        separator: true
        visible: menu.windowCount > 0
    }
    Extras.MenuItem {
        text: menu.windowCount > 1 ? "Close all " + menu.windowCount + " windows" : "Close"
        icon: "window-close"
        visible: menu.windowCount > 0
        onClicked: menu.tasks.requestClose(menu.task)
    }
}
