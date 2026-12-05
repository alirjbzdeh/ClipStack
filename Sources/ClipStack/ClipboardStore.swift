import AppKit
import Combine

enum ClipContent: Equatable {
    case text(String)
    case image(NSImage, Data) // image + PNG data (used for equality and re-copying)

    static func == (lhs: ClipContent, rhs: ClipContent) -> Bool {
        switch (lhs, rhs) {
        case let (.text(a), .text(b)): return a == b
        case let (.image(_, a), .image(_, b)): return a == b
        default: return false
        }
    }
}

struct ClipItem: Identifiable, Equatable {
    let id = UUID()
    let content: ClipContent
    let date: Date
}

/// Watches the system pasteboard and keeps a capped, de-duplicated history.
final class ClipboardStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []

    let maxItems = 50
    private let pasteboard = NSPasteboard.general
    private var lastChangeCount: Int
    private var timer: Timer?
    /// Set when we write to the pasteboard ourselves so we don't re-capture it as new.
    private var ignoreNextChange = false

    init() {
        lastChangeCount = pasteboard.changeCount
        captureCurrent() // seed with whatever is on the clipboard at launch
    }

    func start() {
        // NSPasteboard has no change notification, so poll the cheap changeCount.
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.poll()
        }
    }

    private func poll() {
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        if ignoreNextChange {
            ignoreNextChange = false
            return
        }
        captureCurrent()
    }

    private func captureCurrent() {
        // Skip content apps mark as secret (e.g. password managers).
        let types = pasteboard.types ?? []
        if types.contains(NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")) ||
           types.contains(NSPasteboard.PasteboardType("org.nspasteboard.TransientType")) {
            return
        }

        // Prefer images when the pasteboard holds image data without file URLs.
        let hasFileURL = types.contains(.fileURL)
        if !hasFileURL,
           types.contains(.png) || types.contains(.tiff),
           let image = NSImage(pasteboard: pasteboard),
           let png = image.pngData() {
            add(.image(image, png))
            return
        }

        if let string = pasteboard.string(forType: .string),
           !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            add(.text(string))
        }
    }

    private func add(_ content: ClipContent) {
        items.removeAll { $0.content == content } // move duplicates to the top
        items.insert(ClipItem(content: content, date: Date()), at: 0)
        if items.count > maxItems { items.removeLast(items.count - maxItems) }
    }

    /// Put an item back on the clipboard and move it to the top.
    func copy(_ item: ClipItem) {
        ignoreNextChange = true
        pasteboard.clearContents()
        switch item.content {
        case .text(let s):
            pasteboard.setString(s, forType: .string)
        case .image(_, let png):
            pasteboard.setData(png, forType: .png)
            if let tiff = NSImage(data: png)?.tiffRepresentation {
                pasteboard.setData(tiff, forType: .tiff)
            }
        }
        lastChangeCount = pasteboard.changeCount
        ignoreNextChange = false
        items.removeAll { $0.id == item.id }
        items.insert(ClipItem(content: item.content, date: Date()), at: 0)
    }

    func delete(_ item: ClipItem) {
        items.removeAll { $0.id == item.id }
    }

    func clear() {
        items.removeAll()
    }
}

extension NSImage {
    func pngData() -> Data? {
        guard let tiff = tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }
}
