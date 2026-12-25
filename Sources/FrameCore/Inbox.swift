import Darwin
import Foundation

public struct FileIdentity: Hashable, Sendable {
    let device: dev_t
    let inode: ino_t

    init(_ info: stat) {
        device = info.st_dev
        inode = info.st_ino
    }
}

public struct Frame: Identifiable, Hashable, Sendable {
    public let name: String
    public let modified: Date
    public let byteCount: Int64
    let directoryID: FileIdentity
    let fileID: FileIdentity
    public var id: String { name }
}

public enum Inbox {
    private static let extensions: Set<String> = ["png", "jpg", "jpeg", "heic", "tif", "tiff"]
    public static let maxBytes = 64 * 1024 * 1024

    public static func supports(_ name: String) -> Bool {
        !name.hasPrefix(".") && !name.contains("/") && !name.utf8.contains(0)
            && extensions.contains((name as NSString).pathExtension.lowercased())
    }

    private static func openFolder(_ url: URL) throws -> Int32 {
        guard url.isFileURL else { throw CocoaError(.fileReadUnsupportedScheme) }
        let fd = open(url.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC)
        guard fd >= 0 else { throw CocoaError(.fileReadNoPermission) }
        return fd
    }

    public static func identity(of url: URL) throws -> FileIdentity {
        let fd = try openFolder(url)
        defer { close(fd) }
        return try identity(fd)
    }

    private static func identity(_ fd: Int32) throws -> FileIdentity {
        var info = stat()
        guard fstat(fd, &info) == 0 else { throw CocoaError(.fileReadUnknown) }
        return FileIdentity(info)
    }

    public static func scan(_ folder: URL, expecting expected: FileIdentity? = nil) throws -> [Frame] {
        let fd = try openFolder(folder)
        guard let directory = fdopendir(fd) else {
            close(fd)
            throw CocoaError(.fileReadUnknown)
        }
        defer { closedir(directory) }
        let directoryID = try identity(fd)
        guard expected == nil || directoryID == expected else { throw CocoaError(.fileReadNoSuchFile) }
        let deadline = DispatchTime.now() + .seconds(4)
        var entries = 0
        var result: [Frame] = []
        while true {
            try Task.checkCancellation()
            guard entries <= 50_000, DispatchTime.now() < deadline else { throw CocoaError(.fileReadTooLarge) }
            errno = 0
            guard let entry = readdir(directory) else {
                if errno != 0 { throw CocoaError(.fileReadUnknown) }
                break
            }
            entries += 1
            let name = withUnsafeBytes(of: entry.pointee.d_name) {
                String(decoding: $0.prefix(while: { $0 != 0 }), as: UTF8.self)
            }
            guard supports(name) else { continue }
            var info = stat()
            guard fstatat(fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0,
                  (info.st_mode & S_IFMT) == S_IFREG else { continue }
            let time = Double(info.st_mtimespec.tv_sec) + Double(info.st_mtimespec.tv_nsec) / 1e9
            result.append(Frame(name: name, modified: Date(timeIntervalSince1970: time), byteCount: info.st_size, directoryID: directoryID, fileID: FileIdentity(info)))
        }
        let sorted = result.sorted {
            $0.modified == $1.modified ? $0.name < $1.name : $0.modified > $1.modified
        }
        return Array(sorted.prefix(1500))
    }

    private static func matches(_ frame: Frame, _ info: stat) -> Bool {
        let seconds = Double(info.st_mtimespec.tv_sec) + Double(info.st_mtimespec.tv_nsec) / 1e9
        return (info.st_mode & S_IFMT) == S_IFREG && FileIdentity(info) == frame.fileID
            && info.st_size == frame.byteCount && Date(timeIntervalSince1970: seconds) == frame.modified
    }

    public static func validatedURL(for frame: Frame, in folder: URL) throws -> URL {
        let dir = try openFolder(folder)
        defer { close(dir) }
        var info = stat()
        guard try identity(dir) == frame.directoryID,
              fstatat(dir, frame.name, &info, AT_SYMLINK_NOFOLLOW) == 0,
              matches(frame, info) else { throw CocoaError(.fileReadNoSuchFile) }
        return folder.appendingPathComponent(frame.name)
    }

    public static func read(_ frame: Frame, in folder: URL) throws -> Data {
        try read(name: frame.name, in: folder, expecting: frame)
    }

    public static func read(name: String, in folder: URL, expecting frame: Frame? = nil) throws -> Data {
        guard supports(name) else { throw CocoaError(.fileReadInvalidFileName) }
        let dir = try openFolder(folder)
        defer { close(dir) }
        if let frame, try identity(dir) != frame.directoryID { throw CocoaError(.fileReadNoSuchFile) }
        let fd = openat(dir, name, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw CocoaError(.fileReadNoSuchFile) }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var info = stat()
        guard fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        if let frame, !matches(frame, info) {
            throw CocoaError(.fileReadNoSuchFile)
        }
        guard info.st_size <= maxBytes else { throw CocoaError(.fileReadTooLarge) }
        let data = try handle.read(upToCount: maxBytes + 1) ?? Data()
        guard data.count <= maxBytes else { throw CocoaError(.fileReadTooLarge) }
        return data
    }
}
