# ClipStack

A tiny clipboard history for the Mac menu bar and the Ubuntu (GNOME) top bar.
It remembers the last 50 things you copied (text and images) so you can bring
any of them back.

- [Mac](#mac)
- [Ubuntu / GNOME](#ubuntu--gnome)

## Mac

### Using it

- Press **⇧⌘V** anywhere (or click the clipboard icon in the menu bar) to open your history.
- **↑ / ↓** to move, **↩** to copy the selected item, **1–9** to pick one of the first nine, **Esc** to close.
- Then press **⌘V** to paste it as usual.
- Right-click an item to delete it. **Clear** empties the list.
- Items that password managers mark as secret are never saved.

History is kept in memory only and is cleared when the app quits.

### Installing

1. **[Download ClipStack.dmg](https://github.com/alirjbzdeh/ClipStack/releases/latest/download/ClipStack.dmg)**, open it and drag **ClipStack** into **Applications**.
2. Open ClipStack. The first time, macOS blocks it because it isn't from an
   identified developer. Go to **System Settings → Privacy & Security**,
   scroll down and click **Open Anyway**.

Works on macOS 13 or later, on both Apple Silicon and Intel Macs.

### Building from source

Requires the Xcode Command Line Tools (`xcode-select --install`).

```bash
./build.sh
```

This produces `ClipStack.app` and `ClipStack.dmg` in the project folder.

## Ubuntu / GNOME

ClipStack for Linux is a GNOME Shell extension, because on Ubuntu's Wayland
desktop only the shell itself can watch the clipboard and register a global
shortcut.

### Using it

- Press **Super+Shift+V** anywhere (or click the clipboard icon in the top bar) to open your history.
- **↑ / ↓** to move, **Enter** to copy the selected item, **1–9** to pick one of the first nine, **Esc** to close.
- Then press **Ctrl+V** to paste it as usual.
- Click **×** (or press **Delete**) to remove an item. **Clear** empties the list.
- Items that password managers mark as secret are never saved.

History is kept in memory only and is cleared when you log out or lock the screen.

### Installing

Works on Ubuntu 24.04 and later (GNOME 46–50). Run this in a terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/alirjbzdeh/ClipStack/main/linux/install.sh | bash
```

Then **log out and back in** so GNOME loads it. Or install by hand:
**[download ClipStack-gnome.zip](https://github.com/alirjbzdeh/ClipStack/releases/latest/download/ClipStack-gnome.zip)**,
run `gnome-extensions install --force ClipStack-gnome.zip`, log out and back
in, then run `gnome-extensions enable clipstack@alirjbzdeh.github.io`.

To change the shortcut (for example to Super+V):

```bash
gsettings --schemadir ~/.local/share/gnome-shell/extensions/clipstack@alirjbzdeh.github.io/schemas \
  set org.gnome.shell.extensions.clipstack toggle-menu "['<Super>v']"
```

To remove it: `gnome-extensions uninstall clipstack@alirjbzdeh.github.io`

### Building from source

```bash
./linux/build.sh
```

This produces `linux/ClipStack-gnome.zip`. Install it with `./linux/install.sh linux/ClipStack-gnome.zip`.

## License

Copyright (c) 2026 alirjbzdeh. All rights reserved.

Free for personal, non-commercial use. Commercial use is reserved to the owner.
See [LICENSE](LICENSE) for the full terms.
