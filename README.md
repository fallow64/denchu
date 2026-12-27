# denchū

A Linux desktop set on one street under power lines, after *Serial Experiments Lain*. CachyOS and KDE Plasma 6.8, in a QEMU virtual machine or on a real computer. *Denchū* is the word for a utility pole.

![Two terminals above the street at night](.github/screenshots/desktop.jpg)
![The app menu, with the names of running programs behind it](.github/screenshots/app-menu.jpg)

- The four wires are the four desktops, and every bird is a window. Double-click one to go to its window.
- Window shadows are holes. The names inside them are programs that are really running, and sometimes someone stands there.
- The light follows the clock: moonlight by day, street lamps at night.
- Apps are themed to match: Qt and GTK, Firefox, VS Code, LibreOffice, terminals, login and lock screen, icons, cursors and sounds.

## Run it in a virtual machine

You need an x86-64 computer with KVM, `qemu-full` and `edk2-ovmf`, and Docker to build the disk.

```sh
vm/image/build.sh      # once, about ten minutes
./denchu.sh            # or: RES=2560x1440 MEM=8G ./denchu.sh full
```

Log in as `lain`, password `lain`. Ctrl+Alt+G gives the keyboard back to your own desktop, and Ctrl+Alt+F switches full screen. `shared/` is the folder `~/Shared` inside the VM; screenshots land there.

After you change something in this repository, start the VM again and it installs the change before the login screen. This also puts the settings of the desktop back to the defaults; dotfiles that differ are kept as `*.before-denchu`.

## Install it on a real computer

For Arch or CachyOS with Plasma 6.8. This replaces your login screen, boot screen, panels, shortcuts and theme, and Firefox's `policies.json`. Back up `~/.config` first.

```sh
sudo pacman -S --needed base-devel cmake extra-cmake-modules kcoreaddons kdecoration \
    papirus-icon-theme plymouth sddm rsync
sudo install/install.sh
denchu-setup           # as yourself, not with sudo
```

## Keys

Caps Lock is a second Super key.

| | | | |
|---|---|---|---|
| Super | app menu | Super+C | close window |
| Super+T | terminal | Super+F | maximise |
| Super+V | Firefox | Super+1…4 | go to desktop |
| Super+H | files | Super+Shift+1…4 | send window to desktop |
| Super+E | settings | Super+Space | search |

## Folders

| | |
|---|---|
| `desktop/` | what you see: bar, app menu, wallpaper, window frames, login, lock and boot screens |
| `theme/` | colours, widget style, icons, cursors, sounds, fonts |
| `dotfiles/` | app settings. `home/` is copied into home folders |
| `install/` | puts all of the above on a system and sets up users |
| `street/` | the program that draws the street |
| `vm/` | builds and runs the virtual machine. `dev/` has helpers for images built with `DEV=1` |

## License

[MIT](LICENSE), except for the fonts in `theme/fonts/`, which are under the SIL Open Font License. The icons are [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme) (GPL-3.0), recoloured during installation. *Serial Experiments Lain* belongs to its owners, and nothing from it is copied here.
