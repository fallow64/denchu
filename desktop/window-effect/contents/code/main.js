"use strict";

// Windows open like an overexposed photo that settles down, and burn out white when they close.

function isAnimated(window) {
    const isOrdinary = window.normalWindow || window.dialog;
    return isOrdinary && window.visible !== false && !window.skipsCloseAnimation && !effects.hasActiveFullScreenEffect;
}

effects.windowAdded.connect(window => {
    if (!isAnimated(window)) {
        return;
    }
    window.setData(Effect.WindowAddedGrabRole, effect);   // tells other effects to leave this window alone
    window.openingAnimation = animate({
        window: window,
        duration: animationTime(230),
        animations: [
            { type: Effect.Opacity, from: 0, to: 1, curve: QEasingCurve.OutExpo },
            { type: Effect.Brightness, from: 2.6, to: 1, curve: QEasingCurve.OutQuad },
            {
                type: Effect.Translation,
                from: { value1: 0, value2: 10 },
                to: { value1: 0, value2: 0 },
                curve: QEasingCurve.OutCubic,
            },
        ],
    });
});

effects.windowClosed.connect(window => {
    if (!isAnimated(window)) {
        return;
    }
    if (window.openingAnimation) {
        cancel(window.openingAnimation);
        window.openingAnimation = null;
    }
    window.setData(Effect.WindowClosedGrabRole, effect);
    animate({
        window: window,
        duration: animationTime(170),
        animations: [
            { type: Effect.Opacity, from: 1, to: 0, curve: QEasingCurve.InQuad },
            { type: Effect.Brightness, from: 1, to: 2.4, curve: QEasingCurve.OutQuad },
        ],
    });
});
