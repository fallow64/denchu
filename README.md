# denchū

A dark KDE Plasma 6.8 desktop inspired by *Serial Experiments Lain*, for Arch and CachyOS.

![The desktop](.github/screenshots/desktop.jpg)
![The app menu](.github/screenshots/app-menu.jpg)

- Every open window is a bird on the wallpaper. Double-click it to go to the window.
- The light in the wallpaper follows the time of day.
- Themed: Qt, GTK, Firefox, VS Code, LibreOffice, terminals, login and lock screen, icons, cursors, sounds.

## Install

This replaces your login screen, boot screen, panels, shortcuts, theme and Firefox's `policies.json`.

```sh
./install.sh           # not with sudo
```

Run it again to update, and after every new Plasma version. `denchu-setup` resets the settings and the bar.

## Remove

```sh
denchu-remove
```

This puts your old settings and files back. Packages that were added stay. On btrfs, `install.sh` also offers snapshots; `~/denchu-undo-DATE.txt` says how to use and delete them.

## Try it in a virtual machine

Needs KVM, `qemu-full`, `edk2-ovmf` and Docker.

```sh
vm/image/build.sh      # once, about ten minutes
./vm.sh                # or: RES=2560x1440 MEM=8G ./vm.sh full
```

User and password are `lain`. Ctrl+Alt+G releases the keyboard, Ctrl+Alt+F toggles full screen. `shared/` is `~/Shared` in the VM.

## Keys

Caps Lock is a second Super key.

| Key | |
|---|---|
| Super | app menu |
| Super+T | terminal |
| Super+V | Firefox |
| Super+H | files |
| Super+E | settings |
| Super+C | close window |
| Super+F | maximise |
| Super+1…4 | go to desktop |
| Super+Shift+1…4 | send window to desktop |
| Super+Space | search |

## Folders

| Folder | |
|---|---|
| `desktop/` | bar, app menu, wallpaper, window frames, login, lock and boot screens |
| `theme/` | colours, widget style, icons, cursors, sounds, fonts |
| `dotfiles/` | app settings |
| `install/` | install and remove scripts |
| `street/` | draws the wallpaper |
| `vm/` | virtual machine |

## License

[MIT](LICENSE). Fonts in `theme/fonts/`: SIL Open Font License. Icons: [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme), GPL-3.0, recoloured during installation.
