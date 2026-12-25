import XCTest
@testable import FrameCore

final class InboxTests: XCTestCase {
    private func temporaryRoot() throws -> URL {
        let path = try XCTUnwrap(realpath(FileManager.default.temporaryDirectory.path, nil))
        defer { free(path) }
        return URL(fileURLWithPath: String(cString: path)).appendingPathComponent(UUID().uuidString)
    }

    func testSupportedExtensionsAreCaseInsensitive() {
        for name in ["Image.PNG", "Frame.jpg", "frame.JPEG", "still.heic", "Proof.tif", "Proof.TIFF"] {
            XCTAssertTrue(Inbox.supports(name), name)
        }
        for name in ["image", "scratch.txt", ".hidden.png", "photo.png.zip", "../other.png"] {
            XCTAssertFalse(Inbox.supports(name), name)
        }
    }

    func testScanSortsNewestFirstAndSkipsDirectoriesAndLinks() throws {
        let fm = FileManager.default
        let root = try temporaryRoot()
        let picked = root.appendingPathComponent("Selected")
        try fm.createDirectory(at: picked, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        for (index, name) in ["First.png", "A.jpg", "B.png", "ignore.txt"].enumerated() {
            let url = picked.appendingPathComponent(name)
            try Data([0]).write(to: url)
            try fm.setAttributes([.modificationDate: Date(timeIntervalSince1970: index == 0 ? 100 : 200)], ofItemAtPath: url.path)
        }
        let outside = root.appendingPathComponent("Private.png")
        try Data([42]).write(to: outside)
        try fm.createSymbolicLink(at: picked.appendingPathComponent("Shortcut.png"), withDestinationURL: outside)
        try fm.createDirectory(at: picked.appendingPathComponent("Album.png"), withIntermediateDirectories: false)
        XCTAssertEqual(try Inbox.scan(picked).map(\.name), ["A.jpg", "B.png", "First.png"])
        XCTAssertThrowsError(try Inbox.read(name: "Shortcut.png", in: picked))
        XCTAssertThrowsError(try Inbox.read(name: "../Private.png", in: picked))
        XCTAssertEqual(try Inbox.read(name: "A.jpg", in: picked), Data([0]))
    }
    func testAncestorSymlinkAndReplacedFileAreRejected() throws {
        let fm = FileManager.default
        let root = try temporaryRoot()
        let actual = root.appendingPathComponent("Actual")
        let folder = actual.appendingPathComponent("Inbox")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let link = root.appendingPathComponent("Alias")
        try fm.createSymbolicLink(at: link, withDestinationURL: actual)
        let file = folder.appendingPathComponent("Frame.png")
        try Data([1]).write(to: file)
        let frame = try XCTUnwrap(Inbox.scan(folder).first)
        XCTAssertThrowsError(try Inbox.scan(link.appendingPathComponent("Inbox")))
        try Data([2, 3]).write(to: file, options: .atomic)
        XCTAssertThrowsError(try Inbox.read(frame, in: folder))
    }
}
