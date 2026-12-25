import FrameCore
import SwiftUI

enum Ink {
    static let base = Color(white: 0.075)
    static let rail = Color(white: 0.105)
    static let well = Color(white: 0.045)
    static let line = Color.white.opacity(0.13)
    static let secondary = Color(white: 0.70)
}

struct PrimaryAction: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 15).frame(height: 32)
            .foregroundStyle(Color.black)
            .background(Color(white: configuration.isPressed ? 0.76 : 0.96), in: Capsule())
            .opacity(isEnabled ? 1 : 0.55)
    }
}

struct FrameMark: View {
    var body: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height) / 32
            var mark = Path()
            for (x, y, w, h) in [(2, 2, 21, 4), (2, 6, 4, 17), (9, 26, 21, 4), (26, 9, 4, 17)] {
                mark.addRect(CGRect(x: CGFloat(x)*unit, y: CGFloat(y)*unit, width: CGFloat(w)*unit, height: CGFloat(h)*unit))
            }
            context.fill(mark, with: .foreground)
        }.accessibilityHidden(true)
    }
}

struct InboxView: View {
    @ObservedObject var store: FrameStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pinnedOnly = false

    private var displayed: [Frame] {
        pinnedOnly ? store.items.filter { store.pins.contains($0.name) } : store.items
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                FrameMark().frame(width: 29, height: 29)
                Text("AXO Frame").font(.system(size: 20, weight: .semibold)).tracking(-0.7)
                Spacer()
                if let folder = store.folder {
                    Menu {
                        Button("Choose Folder…", action: store.chooseFolder)
                        Button("Disconnect Folder", action: store.disconnect)
                    } label: {
                        Label(folder.lastPathComponent, systemImage: "folder")
                            .lineLimit(1).truncationMode(.middle)
                    }
                    .fixedSize().frame(maxWidth: 250, alignment: .trailing)
                }
            }
            .padding(.horizontal, 26).frame(height: 60)
            Divider()
            if let folder = store.folder {
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 15) {
                            HStack {
                                Text("Inbox").font(.system(size: 30, weight: .semibold)).tracking(-1.3)
                                Spacer()
                                Button { store.refresh() } label: { Image(systemName: "arrow.clockwise") }
                                    .buttonStyle(.borderless).help("Refresh").accessibilityLabel("Refresh")
                                    .keyboardShortcut("r")
                            }.padding(.top, 21)
                            HStack(spacing: 10) {
                                filter("Recent", count: store.items.count, pinned: false)
                                filter("Pinned", count: store.items.filter { store.pins.contains($0.name) }.count, pinned: true)
                            }
                            if store.readError || (displayed.isEmpty && !store.busy) {
                                Spacer()
                                Text(store.readError ? "Folder unavailable" : pinnedOnly ? "No pinned frames" : "No images yet")
                                    .font(.headline)
                                Text(store.readError ? "Choose the folder again to reconnect." : pinnedOnly ? "Pin an image from its preview." : "Save a screenshot in this folder to see it here.")
                                    .font(.callout).foregroundStyle(Ink.secondary)
                                Spacer()
                            } else {
                                ScrollView {
                                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 135, maximum: 210), spacing: 14)], spacing: 18) {
                                        ForEach(displayed) { frame in
                                            Button {
                                                store.selectedName = frame.name
                                            } label: {
                                                FrameTile(frame: frame, folder: folder, selected: frame.name == store.selectedName, pinned: store.pins.contains(frame.name))
                                            }
                                            .buttonStyle(.plain)
                                            .accessibilityLabel(frame.name)
                                            .accessibilityAddTraits(frame.name == store.selectedName ? .isSelected : [])
                                        }
                                    }.padding(3).padding(.bottom, 12)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .frame(width: min(430, max(325, geo.size.width * 0.37)), height: geo.size.height, alignment: .topLeading)
                        .background(Ink.rail)
                        Divider()
                        if let selected = store.selected {
                            FrameInspector(frame: selected, folder: folder, store: store)
                        } else {
                            VStack(spacing: 12) {
                                FrameMark().frame(width: 64, height: 64).foregroundStyle(.secondary)
                                Text("Select a frame to preview").foregroundStyle(Ink.secondary)
                            }.frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                }
            } else {
                WelcomeView(choose: store.chooseFolder, samples: store.showSamples)
            }
            if let message = store.message {
                Divider()
                HStack {
                    Text(message).font(.callout)
                    Spacer()
                    Button("Dismiss") { store.message = nil }.buttonStyle(.borderless)
                }.padding(12)
            }
        }
        .background(Ink.base).foregroundStyle(.white).tint(.white)
        .onChange(of: store.folder) { _ in pinnedOnly = false }
        .onChange(of: pinnedOnly) { enabled in
            if enabled, !displayed.contains(where: { $0.name == store.selectedName }) {
                store.selectedName = displayed.first?.name
            } else if !enabled && store.selectedName == nil {
                store.selectedName = displayed.first?.name
            }
        }
        .onChange(of: store.pins) { _ in
            if pinnedOnly, !displayed.contains(where: { $0.name == store.selectedName }) {
                store.selectedName = displayed.first?.name
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: pinnedOnly)
    }

    private func filter(_ title: String, count: Int, pinned: Bool) -> some View {
        Button { pinnedOnly = pinned } label: {
            HStack(spacing: 7) {
                Text(title).fontWeight(.medium)
                Text("\(count)").monospacedDigit().foregroundStyle(pinned == pinnedOnly ? .black.opacity(0.65) : Ink.secondary)
            }
            .font(.callout).padding(.horizontal, 12).padding(.vertical, 6)
            .foregroundStyle(pinned == pinnedOnly ? .black : .white)
            .background(pinned == pinnedOnly ? Color.white : .clear, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(pinned == pinnedOnly ? .isSelected : [])
    }
}

private struct FrameTile: View {
    let frame: Frame
    let folder: URL
    let selected: Bool
    let pinned: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack {
                Ink.well
                FrameImage(frame: frame, folder: folder, maxPixels: 420)
                    .padding(6)
            }
            .aspectRatio(1.46, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(selected ? Color.white : Ink.line, lineWidth: selected ? 2 : 1))
            HStack(spacing: 4) {
                if pinned { Image(systemName: "pin.fill").font(.caption2) }
                Text(frame.name).font(.caption).lineLimit(1).truncationMode(.middle)
            }
            .foregroundStyle(selected ? .white : Ink.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
