import QtQuick
import QtQml.Models
import QtQuick.Layouts
import org.denchu

// Opens above an app in the bar when the mouse rests on it: a small live picture of each of its windows. There is only one of
// these, and it moves from app to app.
Item {
    id: previews

    required property var tasks   // the TasksModel
    required property var menu    // the TaskMenu

    property Item button: null    // the TaskButton that it is open for
    readonly property bool isGroup: button?.isGroup ?? false
    readonly property int windowCount: button?.windowCount ?? 0

    // all in one row, so many windows get smaller pictures
    readonly property real pictureWidth: Math.min(320, (Screen.width - 60) / Math.max(1, windowCount) - 16)

    signal done   // a window was chosen, so this can close

    implicitWidth: Math.max(1, windowCount) * (pictureWidth + 16)
    implicitHeight: pictureWidth * 9 / 16 + 44
    Layout.minimumWidth: implicitWidth   // the tooltip only looks at these
    Layout.maximumWidth: implicitWidth
    Layout.minimumHeight: implicitHeight
    Layout.maximumHeight: implicitHeight

    component Entry: WindowPreview {
        width: previews.pictureWidth + 16
        height: previews.implicitHeight
        onChosen: {
            previews.tasks.requestActivate(task);
            previews.done();
        }
        onClosed: previews.tasks.requestClose(task)
        onMenuWanted: {   // above the app's button, because a tooltip cannot have a menu
            previews.menu.openFor(previews.button, task, Qt.point(0, 0));
            previews.done();
        }
    }

    Loader {   // an app with one window
        active: previews.windowCount === 1 && !previews.isGroup
        sourceComponent: Entry {
            info: previews.button.model
            task: previews.tasks.makePersistentModelIndex(previews.button.index)
        }
    }
    Row {
        Repeater {
            model: DelegateModel {
                model: previews.isGroup ? previews.tasks : null
                rootIndex: previews.isGroup ? previews.tasks.makeModelIndex(previews.button.index) : undefined

                delegate: Entry {
                    required property int index
                    required property var model

                    info: model
                    task: previews.tasks.makePersistentModelIndex(previews.button.index, index)
                }
            }
        }
    }
}
