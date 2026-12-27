import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou
import org.kde.plasma.extras as Extras
import org.kde.plasma.plasmoid
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.denchu

// The app menu, laid out like Plasma's own: search on top, categories on the left, apps on the right, power buttons below.
FocusScope {
    id: menu

    required property var applet

    Layout.preferredWidth: 660
    Layout.preferredHeight: 560
    Layout.minimumWidth: Layout.preferredWidth
    Layout.minimumHeight: Math.min(Layout.preferredHeight, Screen.height * 0.8)
    focus: true

    readonly property color textColor: Kirigami.Theme.textColor
    readonly property color faintTextColor: Qt.alpha(textColor, 0.55)
    readonly property color lineColor: Qt.alpha(textColor, 0.13)

    component Label: Text {
        font.family: Wire.sans
        font.pixelSize: 14
        color: menu.textColor
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    // ---------------------------------------------------------------- the apps

    property var allApps: null         // model with every app
    property var rowOfApp: ({})        // app id, like "firefox.desktop" -> its row in allApps
    property var categories: []        // [{name, icon, row}], where row is the row in rootModel, or -1 for the favourites
    property int category: 0

    readonly property bool searching: searchField.text !== ""
    readonly property bool showsFavourites: category === 0
    readonly property var shownApps: showsFavourites || !categories[category] ? null : rootModel.modelForRow(categories[category].row)

    // Saved under the name "dial" in the settings, from when this menu looked like a phone.
    readonly property var savedFavourites: Array.from(Plasmoid.configuration.dial || []).map(appId)
    readonly property var favourites: savedFavourites.filter(id => rowOfApp[id] !== undefined)

    function appId(favouriteId) {
        return String(favouriteId).replace("applications:", "");
    }

    Kicker.RootModel {
        id: rootModel
        appletInterface: menu.applet
        autoPopulate: false
        flat: true
        sorted: true
        appNameFormat: 0
        showAllApps: true
        showAllAppsCategorized: false
        showTopLevelItems: false
        showSeparators: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: false
        Component.onCompleted: refresh()
        onRefreshed: menu.loadCategories()
    }

    function loadCategories() {
        const found = [{ name: "Favourites", icon: "bookmarks", row: -1 }];
        for (let row = 0; row < rootModel.count; row++) {
            const index = rootModel.index(row, 0);
            const name = String(rootModel.data(index, Qt.DisplayRole));
            if (row === 0)
                found.push({ name: "All apps", icon: "applications-all", row: row });
            else if (name.trim())   // separators have no name
                found.push({ name: name, icon: rootModel.data(index, Qt.DecorationRole), row: row });
        }
        categories = found;
        allApps = rootModel.count > 0 ? rootModel.modelForRow(0) : null;
    }

    // Finds out the row of every app. A model like this can only be read by delegates.
    Instantiator {
        id: apps
        model: menu.allApps
        delegate: QtObject {
            required property var model
            readonly property string appId: menu.appId(model.favoriteId)
        }
        onObjectAdded: findRows.restart()
        onObjectRemoved: findRows.restart()
    }
    Timer {
        id: findRows
        interval: 0
        onTriggered: {
            const rows = {};
            for (let row = 0; row < apps.count; row++)
                rows[apps.objectAt(row).appId] = row;
            menu.rowOfApp = rows;
        }
    }

    // ---------------------------------------------------------------- opening, closing, starting things

    Component.onCompleted: reset()

    Connections {
        target: menu.applet
        function onExpandedChanged() {
            if (menu.applet.expanded)
                menu.reset();
        }
    }

    function reset() {
        searchField.text = "";
        category = 0;
        favouriteGrid.currentIndex = -1;
        appList.currentIndex = -1;
        searchField.forceActiveFocus();
    }
    function close() {
        applet.expanded = false;
    }
    function launch(model, row) {
        if (model && row >= 0) {
            model.trigger(row, "", null);
            close();
        }
    }
    function launchFavourite(index) {
        if (favourites[index])
            launch(allApps, rowOfApp[favourites[index]]);
    }

    // ---------------------------------------------------------------- keyboard

    // The search field always has the focus, so that you can start typing at any moment. It passes its keys on to here.
    readonly property var currentView: searching ? resultList : showsFavourites ? favouriteGrid : appList

    function select(index) {
        currentView.currentIndex = Math.max(0, Math.min(currentView.count - 1, index));
    }
    function moveSelection(step) {
        select(currentView.currentIndex < 0 ? 0 : currentView.currentIndex + step);
    }
    function changeCategory(step) {
        category = (category + step + categories.length) % categories.length;
        currentView.currentIndex = -1;
    }
    function openSelection() {
        const index = currentView.currentIndex;
        if (searching)
            resultList.open(Math.max(0, index));
        else if (showsFavourites)
            launchFavourite(index);
        else
            launch(shownApps, index);
    }

    function handleKey(event) {
        const inGrid = currentView === favouriteGrid;
        const rowLength = inGrid ? favouriteGrid.columns : 1;
        event.accepted = true;

        if (event.key === Qt.Key_Escape && searching) {
            searchField.text = "";
        } else if (event.key === Qt.Key_Escape) {
            close();
        } else if (event.key === Qt.Key_Down) {
            moveSelection(rowLength);
        } else if (event.key === Qt.Key_Up) {
            moveSelection(-rowLength);
        } else if (event.key === Qt.Key_Right && inGrid) {
            moveSelection(1);
        } else if (event.key === Qt.Key_Left && inGrid) {
            moveSelection(-1);
        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            if (!searching)
                changeCategory(event.key === Qt.Key_Tab ? 1 : -1);
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            openSelection();
        } else if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            launchFavourite(event.key - Qt.Key_1);
        } else {
            event.accepted = false;   // the search field takes it
        }
    }

    // ---------------------------------------------------------------- search field

    Item {
        id: header
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 58

        Kirigami.Icon {
            id: searchIcon
            anchors.left: parent.left
            anchors.leftMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            source: "search"
            opacity: 0.7
        }
        TextInput {
            id: searchField
            anchors.left: searchIcon.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            focus: true
            clip: true
            font.family: Wire.sans
            font.pixelSize: 17
            color: menu.textColor
            selectByMouse: true
            selectionColor: Kirigami.Theme.highlightColor
            selectedTextColor: Wire.enamel
            onTextChanged: resultList.currentIndex = 0
            Keys.onPressed: event => menu.handleKey(event)

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: !searchField.text
                text: "Search"
                font: searchField.font
                color: menu.faintTextColor
            }
        }
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: menu.lineColor
        }
    }

    // ---------------------------------------------------------------- categories

    ListView {
        id: categoryList
        anchors.left: parent.left
        anchors.top: header.bottom
        anchors.bottom: footer.top
        width: 196
        topMargin: 8
        visible: !menu.searching
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: menu.categories

        delegate: Item {
            id: categoryItem
            required property int index
            required property var modelData
            readonly property bool selected: menu.category === index

            width: categoryList.width
            height: 38

            MenuItemBackground {
                anchors.fill: parent
                anchors.margins: 1
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                selected: categoryItem.selected
                hovered: categoryMouse.containsMouse
            }
            Kirigami.Icon {
                id: categoryIcon
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20
                source: categoryItem.modelData.icon
            }
            Label {
                anchors.left: categoryIcon.right
                anchors.leftMargin: 11
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: categoryItem.modelData.name
                color: categoryItem.selected ? Wire.enamel : menu.textColor
            }

            MouseArea {
                id: categoryMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: menu.category = categoryItem.index
            }
        }
    }
    Rectangle {
        anchors.left: categoryList.right
        anchors.top: header.bottom
        anchors.bottom: footer.top
        width: 1
        visible: !menu.searching
        color: menu.lineColor
    }

    // ---------------------------------------------------------------- favourites, apps or search results

    Item {
        anchors.left: menu.searching ? parent.left : categoryList.right
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.bottom: footer.top
        anchors.margins: 8

        GridView {
            id: favouriteGrid
            readonly property int columns: Math.max(1, Math.floor(width / 108))

            anchors.fill: parent
            visible: !menu.searching && menu.showsFavourites
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.floor(width / columns)
            cellHeight: 108
            currentIndex: -1
            model: menu.favourites

            delegate: Item {
                id: favourite
                required property int index
                required property string modelData
                readonly property var app: menu.allApps ? menu.allApps.index(menu.rowOfApp[modelData], 0) : null

                width: favouriteGrid.cellWidth
                height: favouriteGrid.cellHeight

                MenuItemBackground {
                    anchors.fill: parent
                    anchors.margins: 3
                    selected: favouriteGrid.currentIndex === favourite.index
                    hovered: favouriteMouse.containsMouse
                }
                Kirigami.Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 15
                    width: 48
                    height: 48
                    source: favourite.app ? menu.allApps.data(favourite.app, Qt.DecorationRole) : ""
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 70
                    width: parent.width - 10
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    lineHeight: 0.95
                    font.pixelSize: 13
                    text: favourite.app ? menu.allApps.data(favourite.app, Qt.DisplayRole) || "" : ""
                }
                MouseArea {
                    id: favouriteMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton)
                            contextMenu.openFor(favourite, favourite.modelData, mouse);
                        else
                            menu.launchFavourite(favourite.index);
                    }
                }
            }
        }

        ListView {
            id: appList
            anchors.fill: parent
            visible: !menu.searching && !menu.showsFavourites
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: -1
            model: menu.shownApps
            onModelChanged: {
                currentIndex = -1;
                positionViewAtBeginning();
            }

            delegate: Item {
                id: app
                required property int index
                required property var model

                width: appList.width
                height: 42

                MenuItemBackground {
                    anchors.fill: parent
                    anchors.margins: 1
                    selected: appList.currentIndex === app.index
                    hovered: appMouse.containsMouse
                }
                Kirigami.Icon {
                    id: appIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    source: app.model.decoration
                }
                Label {
                    anchors.left: appIcon.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: app.model.display || ""
                }
                MouseArea {
                    id: appMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton)
                            contextMenu.openFor(app, app.model.favoriteId, mouse);
                        else
                            menu.launch(menu.shownApps, app.index);
                    }
                }
            }
        }

        // Everything KRunner can find: apps, files, settings, sums, units.
        ListView {
            id: resultList
            anchors.fill: parent
            visible: menu.searching
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Milou.ResultsModel {
                id: results
                queryString: searchField.text
                limit: 14
            }

            function open(index) {
                if (count && results.run(results.index(index, 0)))
                    menu.close();
            }

            delegate: Item {
                id: result
                required property int index
                required property var model

                width: resultList.width
                height: 46

                MenuItemBackground {
                    anchors.fill: parent
                    anchors.margins: 1
                    selected: resultList.currentIndex === result.index
                    hovered: resultMouse.containsMouse
                }
                Kirigami.Icon {
                    id: resultIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    source: result.model.decoration
                }
                Column {
                    anchors.left: resultIcon.right
                    anchors.leftMargin: 12
                    anchors.right: keys.visible ? keys.left : resultKind.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter

                    Label {
                        width: parent.width
                        text: result.model.display || ""
                        font.pixelSize: 15
                    }
                    Label {
                        width: parent.width
                        visible: !keys.visible && text !== ""
                        text: result.model.subtext || ""
                        elide: Text.ElideMiddle
                        font.pixelSize: 11
                        color: menu.faintTextColor
                    }
                }
                ShortcutKeys {
                    id: keys
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    shortcuts: result.model.matchId === "krunner_keys" ? result.model.subtext || "" : ""
                    selected: resultList.currentIndex === result.index
                    // Fall back to the normal two-line result for unusually long bindings.
                    visible: shortcuts !== "" && implicitWidth <= result.width / 2
                }
                Label {
                    id: resultKind
                    visible: !keys.visible
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: result.model.category || ""
                    font.pixelSize: 11
                    color: menu.faintTextColor
                }
                MouseArea {
                    id: resultMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: resultList.open(result.index)
                }
            }

            Label {
                anchors.centerIn: parent
                visible: resultList.count === 0 && !results.querying
                text: "Nothing found"
                font.pixelSize: 15
                color: menu.faintTextColor
            }
        }
    }

    // Right click on an app
    Extras.Menu {
        id: contextMenu
        property string app
        readonly property bool isFavourite: menu.savedFavourites.includes(app)

        function openFor(item, favouriteId, mouse) {
            app = menu.appId(favouriteId);
            visualParent = item;
            open(mouse.x, mouse.y);
        }

        Extras.MenuItem {
            text: contextMenu.isFavourite ? "Remove from favourites" : "Add to favourites"
            icon: contextMenu.isFavourite ? "bookmark-remove" : "bookmark-new"
            onClicked: {
                const app = contextMenu.app;
                const saved = menu.savedFavourites;
                Plasmoid.configuration.dial = contextMenu.isFavourite ? saved.filter(id => id !== app) : saved.concat(app);
            }
        }
    }

    // ---------------------------------------------------------------- power buttons

    Sessions.SessionManagement {
        id: session
    }

    component PowerButton: Item {
        id: powerButton
        property alias text: powerLabel.text
        property alias icon: powerIcon.source
        signal clicked

        width: powerLabel.implicitWidth + 46
        height: 34

        MenuItemBackground {
            anchors.fill: parent
            hovered: powerMouse.containsMouse
        }
        Kirigami.Icon {
            id: powerIcon
            anchors.verticalCenter: parent.verticalCenter
            x: 11
            width: 18
            height: 18
        }
        Label {
            id: powerLabel
            anchors.verticalCenter: parent.verticalCenter
            x: 36
            font.pixelSize: 13
        }
        MouseArea {
            id: powerMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                menu.close();
                powerButton.clicked();
            }
        }
    }

    Item {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 50

        Rectangle {
            width: parent.width
            height: 1
            color: menu.lineColor
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter

            PowerButton {
                text: "Lock"
                icon: "system-lock-screen"
                onClicked: session.lock()
            }
            PowerButton {
                text: "Log out"
                icon: "system-log-out"
                onClicked: session.requestLogout(0)
            }
            PowerButton {
                text: "Sleep"
                icon: "system-suspend"
                visible: session.canSuspend
                onClicked: session.suspend()
            }
            PowerButton {
                text: "Restart"
                icon: "system-reboot"
                onClicked: session.requestReboot(0)
            }
            PowerButton {
                text: "Shut down"
                icon: "system-shutdown"
                onClicked: session.requestShutdown(0)
            }
        }
    }
}
