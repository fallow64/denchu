import QtQuick
import org.kde.kirigami as Kirigami

// Shows which entry of the app menu is selected, and which one is under the mouse.
Rectangle {
    property bool selected: false
    property bool hovered: false

    color: {
        if (selected)
            return Kirigami.Theme.highlightColor;
        return hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.09) : "transparent";
    }
}
