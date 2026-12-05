import SwiftUI

struct HistoryView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var selection: SelectionModel
    var onPick: (ClipItem) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Clipboard").font(.headline)
                Spacer()
                Text("⇧⌘V").font(.caption).foregroundStyle(.secondary)
                Button("Clear") { store.clear() }
                    .buttonStyle(.borderless)
                    .disabled(store.items.isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            if store.items.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "doc.on.clipboard").font(.largeTitle).foregroundStyle(.secondary)
                    Text("Copy something to get started").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(store.items.enumerated()), id: \.element.id) { index, item in
                                ClipRow(item: item, index: index, isSelected: index == selection.index)
                                    .id(item.id)
                                    .contentShape(Rectangle())
                                    .onTapGesture { onPick(item) }
                                    .contextMenu {
                                        Button("Copy") { onPick(item) }
                                        Button("Delete") { store.delete(item) }
                                    }
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: selection.index) { newValue in
                        guard store.items.indices.contains(newValue) else { return }
                        proxy.scrollTo(store.items[newValue].id)
                    }
                }
            }

            Divider()
            HStack {
                Text("↑↓ select · ↩ copy · 1–9 quick pick")
                    .font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
                    .buttonStyle(.borderless).font(.caption)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .frame(width: 360, height: 460)
    }
}

struct ClipRow: View {
    let item: ClipItem
    let index: Int
    let isSelected: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(index < 9 ? "\(index + 1)" : " ")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 12)

            switch item.content {
            case .text(let s):
                Text(s.trimmingCharacters(in: .whitespacesAndNewlines))
                    .lineLimit(3)
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity, alignment: .leading)
            case .image(let img, _):
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxHeight: 80, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? Color.accentColor.opacity(0.25) : Color.primary.opacity(0.04))
        )
    }
}

final class SelectionModel: ObservableObject {
    @Published var index = 0
}
