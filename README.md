# denchū

A dark KDE Plasma 6.8 desktop inspired by *Serial Experiments Lain*. It runs on CachyOS in a QEMU virtual machine, or on a real computer. *Denchū* means utility pole.

![Two terminals above the street at night](.github/screenshots/desktop.jpg)
![The app menu, with the names of running programs behind it](.github/screenshots/app-menu.jpg)

- The wallpaper has four wires for the four desktops, and a bird for every open window. Double-click a bird to go to its window.
- Window shadows on the wallpaper show the names of running programs.
- The light in the wallpaper changes with the time of day.
- Themed: Qt and GTK, Firefox, VS Code, LibreOffice, terminals, login and lock screen, icons, cursors and sounds.

## Run it in a virtual machine

You need an x86-64 computer with KVM, `qemu-full` and `edk2-ovmf`, and Docker to build the disk.

```sh
vm/image/build.sh      # once, about ten minutes
./vm.sh                # or: RES=2560x1440 MEM=8G ./vm.sh full
```

Log in as `lain`, password `lain`. Ctrl+Alt+G gives the keyboard back to your own desktop, and Ctrl+Alt+F switches full screen. `shared/` is the folder `~/Shared` inside the VM; screenshots land there.

After you change something in this repository, start the VM again and it installs the change before the login screen. Settings that you changed yourself stay.

## Install it on a real computer

For Arch or CachyOS with Plasma 6.8. This replaces your login screen, boot screen, panels, shortcuts and theme, and Firefox's `policies.json`.

```sh
./install.sh           # as yourself, not with sudo
```

### Changing things afterwards

Change the files here, not the installed ones, then run `./install.sh` again. It installs what changed and restarts only what needs it. Your bar stays as it is.

- What you change in System Settings stays as you set it, but does not end up here. To have it on every computer, add it to `install/user-setup.sh`.
- Files from `dotfiles/home/` are only copied again if they changed here. If you had changed yours too, it is kept as `*.yours-DATE`. For Alacritty, put your own settings in `~/.config/alacritty/own.toml`.
- After an update to a new version of Plasma, run `./install.sh` again, so that the widget style matches it. The window frames are compiled again by themselves.
- `denchu-setup` starts over: it also rebuilds the bar from `desktop/layout.js`, with the apps that you have pinned.

### Removing it

To undo it, run `denchu-remove`. It also works if the install stopped halfway. It deletes what was installed and puts back the settings and files from before. What you changed in those settings since then is kept in `~/denchu-removed-*`. Packages that `install.sh` added stay. The old shortcuts come back when you log in the next time.

On btrfs, `install.sh` also offers to take snapshots of the system and of `/home` before the first install, and before updates that change the boot or login screen. They are for when `denchu-remove` is not enough. How to go back to them, and how to delete them, is written to `~/denchu-undo-DATE.txt`.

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
