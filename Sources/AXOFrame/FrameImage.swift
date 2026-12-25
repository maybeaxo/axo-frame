import FrameCore
import ImageIO
import SwiftUI

struct FrameImage: View {
    let frame: Frame
    let folder: URL
    let maxPixels: Int
    @State private var bitmap: CGImage?
    @State private var failed = false

    var body: some View {
        ZStack {
            if let bitmap {
                Image(decorative: bitmap, scale: 1).resizable().scaledToFit()
            } else if failed {
                Label("Preview unavailable", systemImage: "photo")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .task(id: frame) {
            bitmap = nil
            failed = false
            let result = await Rasterizer.shared.image(frame, folder: folder, maxPixels: maxPixels)
            guard !Task.isCancelled else { return }
            bitmap = result
            failed = result == nil
        }
    }
}
