# ClipStack

A tiny clipboard history app for the Mac menu bar. It remembers the last 50
things you copied (text and images) so you can bring any of them back.

## Using it

- Press **⇧⌘V** anywhere (or click the clipboard icon in the menu bar) to open your history.
- **↑ / ↓** to move, **↩** to copy the selected item, **1–9** to pick one of the first nine, **Esc** to close.
- Then press **⌘V** to paste it as usual.
- Right-click an item to delete it. **Clear** empties the list.
- Items that password managers mark as secret are never saved.

History is kept in memory only and is cleared when the app quits.

## Installing

1. **[Download ClipStack.dmg](https://github.com/alirjbzdeh/ClipStack/releases/latest/download/ClipStack.dmg)**, open it and drag **ClipStack** into **Applications**.
2. Open ClipStack. The first time, macOS blocks it because it isn't from an
   identified developer. Go to **System Settings → Privacy & Security**,
   scroll down and click **Open Anyway**.

Works on macOS 13 or later, on both Apple Silicon and Intel Macs.

## Building from source

Requires the Xcode Command Line Tools (`xcode-select --install`).

```bash
./build.sh
```

This produces `ClipStack.app` and `ClipStack.dmg` in the project folder.

## License

Copyright (c) 2026 alirjbzdeh. All rights reserved.

Free for personal, non-commercial use. Commercial use is reserved to the owner.
See [LICENSE](LICENSE) for the full terms.
