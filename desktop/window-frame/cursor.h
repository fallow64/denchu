// Tells the wallpaper where the mouse is and how fast the screen is. Wayland hides that from everything except KWin, and this
// plugin runs inside KWin.
#pragma once

#include <QCursor>
#include <QDBusConnection>
#include <QGuiApplication>
#include <QObject>
#include <QScreen>

class CursorService : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.denchu.Cursor")

public:
    static void start()
    {
        auto service = new CursorService(qGuiApp);
        QDBusConnection::sessionBus().registerObject(QStringLiteral("/org/denchu/Cursor"), service,
                                                     QDBusConnection::ExportScriptableSlots);
    }

public Q_SLOTS:
    // {x, y}, in the coordinates that windows are placed in
    Q_SCRIPTABLE QList<int> position() const
    {
        const QPoint position = QCursor::pos();
        return {position.x(), position.y()};
    }

    // of the screen at this place, in frames per second
    Q_SCRIPTABLE double refreshRate(int x, int y) const
    {
        const QScreen *screen = qGuiApp->screenAt(QPoint(x, y));
        return screen ? screen->refreshRate() : 60;
    }

private:
    using QObject::QObject;
};
