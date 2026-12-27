// Runs in KWin; place.sh fills in PLACES: [{name, nth, x, y, width, height}, ...]
function windowsNamed(name) {
    return workspace.windowList().filter(window =>
        window.normalWindow &&
        window.desktops.includes(workspace.currentDesktop) &&
        window.resourceClass.toLowerCase().includes(name));
}

for (const place of PLACES) {
    const window = windowsNamed(place.name)[place.nth];
    if (!window) {
        continue;
    }
    window.setMaximize(false, false);
    window.frameGeometry = { x: place.x, y: place.y, width: place.width, height: place.height };
    workspace.activeWindow = window;
}
