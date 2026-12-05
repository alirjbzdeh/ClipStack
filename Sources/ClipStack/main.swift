import AppKit
import Carbon
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = ClipboardStore()
    private let selection = SelectionModel()
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var hotKey: HotKey?
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "ClipStack")
            button.action = #selector(togglePopover)
            button.target = self
        }

        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: HistoryView(store: store, selection: selection) { [weak self] item in
                self?.pick(item)
            }
        )

        store.start()

        // ⇧⌘V opens the history from anywhere.
        hotKey = HotKey(keyCode: UInt32(kVK_ANSI_V),
                        modifiers: UInt32(cmdKey | shiftKey)) { [weak self] in
            self?.togglePopover()
        }

        // Keyboard navigation while the popover is open.
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.popover.isShown else { return event }
            return self.handleKey(event) ? nil : event
        }
    }

    @objc private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = statusItem.button {
            selection.index = 0
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func pick(_ item: ClipItem) {
        store.copy(item)
        popover.performClose(nil)
        NSApp.hide(nil) // return focus to the previous app so ⌘V pastes there
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        let items = store.items
        switch Int(event.keyCode) {
        case kVK_DownArrow:
            selection.index = min(selection.index + 1, max(items.count - 1, 0)); return true
        case kVK_UpArrow:
            selection.index = max(selection.index - 1, 0); return true
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if items.indices.contains(selection.index) { pick(items[selection.index]) }
            return true
        case kVK_Escape:
            popover.performClose(nil); return true
        default:
            if let c = event.charactersIgnoringModifiers, let n = Int(c), (1...9).contains(n),
               items.indices.contains(n - 1) {
                pick(items[n - 1]); return true
            }
            return false
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // menu bar only, no Dock icon
app.run()
