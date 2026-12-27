// The window frame: a title bar that is one sheet with the app below it, and a one pixel outline.
#include "cursor.h"
#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/Decoration>
#include <KDecoration3/DecorationButton>
#include <KDecoration3/DecorationButtonGroup>
#include <KDecoration3/DecorationSettings>
#include <KDecoration3/DecorationShadow>
#include <KPluginFactory>
#include <QPainter>

using namespace KDecoration3;
using Type = DecorationButtonType;

namespace
{
const QColor blood(0x8d, 0x1f, 0x31);
const QColor caution(0xe4, 0xb4, 0x00);
const QColor ink(0x17, 0x13, 0x1c);
const QColor enamel(0xee, 0xf1, 0xec);

constexpr int titleBarHeight = 32;
constexpr int buttonHeight = 28;
constexpr int buttonWidth = 30;
constexpr int menuButtonWidth = 26;
}

class Frame : public Decoration
{
    Q_OBJECT

public:
    explicit Frame(QObject *parent = nullptr, const QVariantList &arguments = {})
        : Decoration(parent, arguments)
    {
    }

    bool init() override;
    void paint(QPainter *painter, const QRectF &repaintArea) override;

    QColor background() const { return color(ColorRole::TitleBar); }
    QColor foreground() const { return color(ColorRole::Foreground); }

private:
    QColor color(ColorRole role) const;
    void refresh();
    void updateLayout();
    void updateShadow();

    DecorationButtonGroup *m_leftButtons = nullptr;
    DecorationButtonGroup *m_rightButtons = nullptr;
};

class Button : public DecorationButton
{
    Q_OBJECT

public:
    Button(Type type, Decoration *frame, QObject *parent)
        : DecorationButton(type, frame, parent)
    {
        setGeometry(QRectF(0, 0, type == Type::Menu ? menuButtonWidth : buttonWidth, buttonHeight));
    }

    static DecorationButton *create(Type type, Decoration *frame, QObject *parent) { return new Button(type, frame, parent); }

    void paint(QPainter *painter, const QRectF &repaintArea) override;

private:
    void paintCloseSign(QPainter *painter, bool isLit) const;
};

// ---------------------------------------------------------------- buttons

void Button::paint(QPainter *painter, const QRectF &)
{
    auto frame = qobject_cast<Frame *>(decoration());
    if (!frame || !isVisible()) {
        return;
    }
    const bool isLit = isHovered() || isPressed();
    const bool isClose = type() == Type::Close;

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);

    QColor foreground = frame->foreground();
    if (isLit) {
        painter->fillRect(geometry().adjusted(0, isPressed() ? 2 : 0, 0, 0), isClose ? blood : frame->foreground());
        foreground = isClose ? enamel : frame->background();
    } else if (isChecked() && type() != Type::Maximize) {
        QColor pale = foreground;
        pale.setAlphaF(.18);
        painter->fillRect(geometry(), pale);
    }

    QPen pen(foreground, 1.7);
    pen.setCapStyle(Qt::FlatCap);
    pen.setJoinStyle(Qt::MiterJoin);
    painter->setPen(pen);
    painter->setBrush(Qt::NoBrush);
    painter->translate(geometry().center());   // the signs below are drawn around 0, 0

    switch (type()) {
    case Type::Menu:
        painter->resetTransform();
        frame->window()->icon().paint(painter, QRectF(geometry().center() - QPointF(8, 8), QSizeF(16, 16)).toRect());
        break;
    case Type::Minimize:
        painter->drawLine(QPointF(-5.5, 4), QPointF(5.5, 4));
        break;
    case Type::Maximize:
        if (isChecked()) {   // two sheets, one behind the other
            painter->drawRect(QRectF(-5, -2.5, 7.5, 7.5));
            painter->drawPolyline(QPolygonF{{-2.2, -5}, {5, -5}, {5, 2.2}});
        } else {
            painter->drawRect(QRectF(-5, -5, 10, 10));
        }
        break;
    case Type::Close:
        paintCloseSign(painter, isLit);
        break;
    case Type::KeepAbove:
        painter->drawPolyline(QPolygonF{{-5, 1}, {0, -4}, {5, 1}});
        painter->drawLine(QPointF(-5, 5), QPointF(5, 5));
        break;
    case Type::KeepBelow:
        painter->drawPolyline(QPolygonF{{-5, -1}, {0, 4}, {5, -1}});
        painter->drawLine(QPointF(-5, -5), QPointF(5, -5));
        break;
    case Type::OnAllDesktops:
        for (int y : {-4, 0, 4}) {
            painter->drawLine(QPointF(-6, y), QPointF(6, y));
        }
        break;
    case Type::Shade:
        painter->drawLine(QPointF(-5, -4), QPointF(5, -4));
        break;
    case Type::ContextHelp: {
        QFont font = frame->settings()->font();
        font.setBold(true);
        painter->setFont(font);
        painter->drawText(QRectF(-10, -10, 20, 20), Qt::AlignCenter, QStringLiteral("?"));
        break;
    }
    default:
        painter->drawEllipse(QPointF(0, 0), 3, 3);
    }
    painter->restore();
}

// Two crossed strips of plastic, like a hair clip: yellow with a dark outline on the active window.
void Button::paintCloseSign(QPainter *painter, bool isLit) const
{
    auto paintCross = [painter](const QColor &color, qreal width) {
        constexpr qreal reach = 5.6;
        QPen pen(color, width);
        pen.setCapStyle(Qt::SquareCap);
        painter->setPen(pen);
        painter->drawLine(QPointF(-reach, -reach), QPointF(reach, reach));
        painter->drawLine(QPointF(reach, -reach), QPointF(-reach, reach));
    };

    if (isLit) {
        paintCross(enamel, 2.4);
    } else if (decoration()->window()->isActive()) {
        paintCross(ink, 5.4);
        paintCross(caution, 3);
    } else {
        QColor pale = qobject_cast<Frame *>(decoration())->foreground();
        pale.setAlphaF(.7);
        paintCross(pale, 1.8);
    }
}

// ---------------------------------------------------------------- frame

QColor Frame::color(ColorRole role) const
{
    return window()->color(window()->isActive() ? ColorGroup::Active : ColorGroup::Inactive, role);
}

bool Frame::init()
{
    m_leftButtons = new DecorationButtonGroup(DecorationButtonGroup::Position::Left, this, &Button::create);
    m_rightButtons = new DecorationButtonGroup(DecorationButtonGroup::Position::Right, this, &Button::create);

    connect(window(), &DecoratedWindow::activeChanged, this, &Frame::refresh);
    connect(window(), &DecoratedWindow::paletteChanged, this, &Frame::refresh);
    connect(window(), &DecoratedWindow::maximizedChanged, this, &Frame::refresh);
    connect(window(), &DecoratedWindow::widthChanged, this, &Frame::updateLayout);          // the shadow stays the same
    connect(window(), &DecoratedWindow::heightChanged, this, &Frame::updateLayout);
    connect(settings().get(), &DecorationSettings::reconfigured, this, &Frame::refresh);

    auto repaintTitleBar = [this] {
        update(titleBar());
    };
    connect(window(), &DecoratedWindow::captionChanged, this, repaintTitleBar);
    connect(window(), &DecoratedWindow::iconChanged, this, repaintTitleBar);

    refresh();
    return true;
}

void Frame::refresh()
{
    updateLayout();
    updateShadow();
}

void Frame::updateLayout()
{
    // A maximised window has no outline, and its buttons reach into the corner of the screen.
    const bool isMaximized = window()->isMaximized();
    const qreal outline = isMaximized ? 0 : 1;

    setOpaque(true);
    setBorders(QMarginsF(outline, titleBarHeight, outline, outline));
    setResizeOnlyBorders(isMaximized ? QMarginsF() : QMarginsF(8, 6, 8, 8));   // outside the window
    setTitleBar(QRectF(0, 0, size().width(), titleBarHeight));

    m_leftButtons->setSpacing(0);
    m_leftButtons->setPos(QPointF(isMaximized ? 6 : 8, 0));
    m_rightButtons->setSpacing(0);
    m_rightButtons->setPos(QPointF(size().width() - m_rightButtons->geometry().width() - outline, outline));
    update();
}

// Only a thin dark edge. The real shadow falls on the houses, and is drawn by the wallpaper.
void Frame::updateShadow()
{
    if (window()->isMaximized()) {
        setShadow({});
        return;
    }
    constexpr int padding = 12;
    constexpr int middle = 64;
    constexpr int imageSize = 2 * middle + 1;
    const int offset = window()->isActive() ? 5 : 3;

    QImage image(imageSize, imageSize, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QPainter painter(&image);
    painter.fillRect(padding + offset, padding + offset, imageSize - 2 * padding, imageSize - 2 * padding,
                     QColor::fromRgbF(0, 0, 0, window()->isActive() ? .62 : .34));
    painter.end();

    auto shadow = std::make_shared<DecorationShadow>();
    shadow->setShadow(image);
    shadow->setPadding(QMarginsF(padding, padding, padding, padding));
    shadow->setInnerShadowRect(QRectF(middle, middle, 1, 1));   // KWin stretches this pixel
    setShadow(shadow);
}

void Frame::paint(QPainter *painter, const QRectF &repaintArea)
{
    const QRectF whole(QPointF(0, 0), size());

    painter->save();
    painter->setClipRect(repaintArea, Qt::IntersectClip);
    painter->fillRect(whole, background());

    if (!window()->isMaximized()) {
        const QColor outline(window()->isActive() ? 0x8b8c96 : 0x3a3944);
        painter->fillRect(QRectF(0, 0, whole.width(), 1), outline);
        painter->fillRect(QRectF(0, 0, 1, whole.height()), outline);
        painter->fillRect(QRectF(whole.width() - 1, 0, 1, whole.height()), outline);
        painter->fillRect(QRectF(0, whole.height() - 1, whole.width(), 1), outline);
    }

    const QFont font = settings()->font();
    const qreal left = m_leftButtons->geometry().right() + 7;
    const qreal right = m_rightButtons->geometry().left() - 10;
    const QRectF titleArea(left, 0, right - left, buttonHeight);
    const QString title = QFontMetricsF(font).elidedText(window()->caption(), Qt::ElideMiddle, titleArea.width());
    painter->setFont(font);
    painter->setPen(foreground());
    painter->drawText(titleArea, Qt::AlignVCenter | Qt::AlignLeft | Qt::TextSingleLine, title);

    m_leftButtons->paint(painter, repaintArea);
    m_rightButtons->paint(painter, repaintArea);
    painter->restore();
}

K_PLUGIN_FACTORY_WITH_JSON(DenchuFactory, "metadata.json", registerPlugin<Frame>(); CursorService::start();)

#include "deco.moc"
