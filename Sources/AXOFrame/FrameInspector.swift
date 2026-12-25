import FrameCore
import SwiftUI

struct FrameInspector: View {
    let frame: Frame
    let folder: URL
    @ObservedObject var store: FrameStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var copiedName: String?
    @State private var copying = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Preview").font(.headline)
                Spacer()
                Button { store.togglePin() } label: {
                    Label(store.pins.contains(frame.name) ? "Unpin" : "Pin", systemImage: store.pins.contains(frame.name) ? "pin.fill" : "pin")
                }.keyboardShortcut("p", modifiers: [.command, .shift])
            }.padding(.horizontal, 24).frame(height: 62)
            GeometryReader { geo in
                ZStack {
                    Ink.well
                    Canvas { context, size in
                        var path = Path()
                        for x in stride(from: 12, to: size.width, by: 18) {
                            for y in stride(from: 12, to: size.height, by: 18) {
                                path.addRect(CGRect(x: x, y: y, width: 1, height: 1))
                            }
                        }
                        context.fill(path, with: .color(.white.opacity(0.14)))
                    }
                    FrameImage(frame: frame, folder: folder, maxPixels: 1800)
                        .frame(width: max(1, geo.size.width - 44), height: max(1, geo.size.height - 44))
                        .id(frame)
                        .transition(.opacity)
                }
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Ink.line))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: frame)
            }.padding(.horizontal, 24)
            VStack(alignment: .leading, spacing: 8) {
                Text(frame.name).font(.system(size: 23, weight: .semibold)).tracking(-0.7)
                    .lineLimit(2).truncationMode(.middle)
                HStack(spacing: 9) {
                    Text((frame.name as NSString).pathExtension.uppercased())
                    Text("·")
                    Text(ByteCountFormatter.string(fromByteCount: frame.byteCount, countStyle: .file))
                    Text("·")
                    Text(frame.modified.formatted(date: .abbreviated, time: .shortened))
                }.font(.caption).foregroundStyle(Ink.secondary)
                HStack(spacing: 12) {
                    Button {
                        Task {
                            copying = true
                            let success = await store.copyImage()
                            copying = false
                            if success {
                                copiedName = frame.name
                                try? await Task.sleep(nanoseconds: 1_300_000_000)
                                if copiedName == frame.name { copiedName = nil }
                            }
                        }
                    } label: {
                        Label(copiedName == frame.name ? "Copied" : "Copy image", systemImage: copiedName == frame.name ? "checkmark" : "doc.on.doc")
                    }
                    .disabled(copying)
                    .keyboardShortcut("c")
                    .buttonStyle(PrimaryAction())
                    Button(action: store.reveal) { Label("Show in Finder", systemImage: "folder") }
                        .keyboardShortcut("r", modifiers: [.command, .shift])
                }.controlSize(.large).padding(.top, 8)
            }.padding(24)
        }
    }
}
