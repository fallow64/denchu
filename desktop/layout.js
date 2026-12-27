// The desktop's layout: one bar at the bottom, and the street as the wallpaper.
// Plasma runs this when the desktop is set up for the first time.
const pinnedApps = findPinnedApps();
for (const panel of panels()) {
    panel.remove();
}

const bar = new Panel();
bar.location = "bottom";
bar.height = 48;   // our parts of the bar grow with it
bar.lengthMode = "fill";
bar.floating = false;
bar.hiding = "none";
bar.opacity = "opaque";

const apps = bar.addWidget("org.denchu.crossarm");
apps.globalShortcut = "Alt+F1";   // KWin sends this when Super is pressed alone
const windowBar = bar.addWidget("org.denchu.plates");
if (pinnedApps.length) {
    windowBar.currentConfigGroup = ["General"];
    windowBar.writeConfig("launchers", pinnedApps);
}
setUpTray(bar.addWidget("org.kde.plasma.systemtray"));
bar.addWidget("org.denchu.address");

for (const desktop of desktops()) {
    desktop.wallpaperPlugin = "org.denchu.town";
}

// The apps that are pinned now, to all bars together, whether those are KDE's or already ours
function findPinnedApps() {
    const taskBars = ["org.denchu.plates", "org.kde.plasma.icontasks", "org.kde.plasma.taskmanager"];
    const pinned = [];
    for (const panel of panels()) {
        for (const widget of panel.widgets()) {
            if (!taskBars.includes(widget.type))
                continue;
            widget.currentConfigGroup = ["General"];
            const saved = String(widget.readConfig("launchers", ""));
            for (const app of saved.split(",")) {
                if (app && !pinned.includes(app))
                    pinned.push(app);
            }
        }
    }
    return pinned;
}

// Few icons, and all of them in the bar, so that there is no need for a menu with hidden ones.
// To add or remove some: right-click the tray, "Configure System Tray".
function setUpTray(tray) {
    const always = ["org.kde.plasma.notifications", "org.kde.plasma.clipboard", "org.kde.plasma.devicenotifier"];
    const wanted = [
        ...always,
        "org.kde.plasma.volume",
        "org.kde.plasma.brightness",
        "org.kde.plasma.networkmanagement",
        "org.kde.plasma.bluetooth",
        "org.kde.plasma.keyboardlayout",
        "org.kde.plasma.keyboardindicator",
        "org.kde.plasma.cameraindicator",
        "org.kde.plasma.manage-inputmethod",
    ];
    const unwanted = [
        "org.kde.plasma.mediacontroller",   // the bar has its own
        "org.kde.plasma.weather",
        "org.kde.plasma.dwellclicker",
        "org.kde.kdeconnect",
        "org.kde.kscreen",
    ];
    const isLaptop = ["BAT0", "BAT1"].some(name => fileExists("/sys/class/power_supply/" + name));
    (isLaptop ? wanted : unwanted).push("org.kde.plasma.battery");

    tray.currentConfigGroup = ["General"];
    tray.writeConfig("extraItems", wanted);
    tray.writeConfig("knownItems", wanted.concat(unwanted));   // Plasma adds everything that it doesn't know yet
    tray.writeConfig("shownItems", always);
}
