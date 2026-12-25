import AppKit
import SwiftUI
import XCTest
@testable import AXOFrame

@MainActor
final class FrameAppTests: XCTestCase {
    private var sampleFolder: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Assets/Sample Frames")
    }

    private func isolatedStore() -> FrameStore {
        FrameStore(preferences: UserDefaults(suiteName: "FrameTests." + UUID().uuidString)!)
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<100 {
            if condition() { return }
            try await Task.sleep(nanoseconds: 30_000_000)
        }
        throw NSError(domain: "FrameTests.Timeout", code: 1)
    }

    func testFixtureSelectionPinAndCopyAtOriginalSize() async throws {
        let store = isolatedStore()
        XCTAssertNil(store.folder)
        store.activate(sampleFolder, samples: true, remember: false)
        try await waitUntil { store.items.count == 6 }
        store.selectedName = "Contour field.png"
        store.togglePin()
        XCTAssertTrue(store.pins.contains("Contour field.png"))
        let clipboard = NSPasteboard.withUniqueName()
        defer { clipboard.releaseGlobally() }
        let copied = await store.copyImage(to: clipboard)
        XCTAssertTrue(copied)
        let png = try XCTUnwrap(clipboard.data(forType: .png))
        let image = try XCTUnwrap(NSBitmapImageRep(data: png))
        XCTAssertEqual(image.pixelsWide, 960)
        XCTAssertEqual(image.pixelsHigh, 640)
        store.disconnect()
        XCTAssertNil(store.folder)
        XCTAssertTrue(store.items.isEmpty)
    }

    func testFinderReceivesOnlyCurrentSelection() async throws {
        let store = isolatedStore()
        store.activate(sampleFolder, samples: true, remember: false)
        try await waitUntil { store.items.count == 6 }
        store.selectedName = "Contour field.png"
        var revealed: [URL] = []
        store.reveal(using: { revealed = $0 })
        XCTAssertEqual(revealed, [sampleFolder.appendingPathComponent("Contour field.png")])
        store.selectedName = "../outside.png"
        revealed = []
        store.reveal(using: { revealed = $0 })
        XCTAssertTrue(revealed.isEmpty)
    }

    func testWatchedFolderUpdatesAfterFileArrival() async throws {
        let temp = try XCTUnwrap(realpath(FileManager.default.temporaryDirectory.path, nil))
        defer { free(temp) }
        let folder = URL(fileURLWithPath: String(cString: temp)).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = isolatedStore()
        store.activate(folder, samples: false, remember: false)
        defer { store.disconnect() }
        let arrival = folder.appendingPathComponent("Arrival.png")
        try FileManager.default.copyItem(at: sampleFolder.appendingPathComponent("Phase shift.png"), to: arrival)
        try await waitUntil { store.items.count == 1 }
        XCTAssertEqual(store.selectedName, "Arrival.png")
        try FileManager.default.removeItem(at: arrival)
        try await waitUntil { store.items.isEmpty }
        XCTAssertNil(store.selectedName)
    }

    func testRenderFixtureInbox() async throws {
        _ = NSApplication.shared
        let store = isolatedStore()
        let content = NSHostingView(rootView: InboxView(store: store).preferredColorScheme(.dark))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1080, height: 680),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = content
        window.orderBack(nil)
        defer { window.close() }
        content.layoutSubtreeIfNeeded()
        if let directory = ProcessInfo.processInfo.environment["AXO_PREVIEW_OUTPUT"] {
            window.displayIfNeeded()
            let welcome = try XCTUnwrap(content.bitmapImageRepForCachingDisplay(in: content.bounds))
            content.cacheDisplay(in: content.bounds, to: welcome)
            let url = URL(fileURLWithPath: directory).appendingPathComponent("welcome.png")
            try XCTUnwrap(welcome.representation(using: .png, properties: [:])).write(to: url)
        }
        store.activate(sampleFolder, samples: true, remember: false)
        try await waitUntil { store.items.count == 6 }
        store.selectedName = "Phase shift.png"
        store.togglePin()
        try await Task.sleep(nanoseconds: 850_000_000)
        window.displayIfNeeded()
        let bitmap = try XCTUnwrap(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: bitmap)
        XCTAssertGreaterThanOrEqual(bitmap.pixelsWide, 1080)
        if let directory = ProcessInfo.processInfo.environment["AXO_PREVIEW_OUTPUT"] {
            let url = URL(fileURLWithPath: directory).appendingPathComponent("inbox.png")
            try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: url)
        }
    }
}
