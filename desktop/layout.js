// The desktop's layout: one bar at the bottom, and the street as the wallpaper.
// Plasma runs this when the desktop is set up for the first time.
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
bar.addWidget("org.denchu.plates");
bar.addWidget("org.kde.plasma.systemtray");
bar.addWidget("org.denchu.address");

for (const desktop of desktops()) {
    desktop.wallpaperPlugin = "org.denchu.town";
}
