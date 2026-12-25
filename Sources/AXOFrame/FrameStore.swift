import AppKit
import FrameCore
import ImageIO

@MainActor
final class FrameStore: ObservableObject {
    @Published private(set) var folder: URL?
    @Published private(set) var items: [Frame] = []
    @Published var selectedName: String?
    @Published private(set) var reviewingSamples = false
    @Published private(set) var pins: Set<String> = []
    @Published private(set) var busy = false
    @Published var message: String?
    @Published private(set) var readError = false

    private var watcher: DispatchSourceFileSystemObject?
    private var refreshTask: Task<Void, Never>?
    private var folderID: FileIdentity?
    private var accessURL: URL?
    private let prefs: UserDefaults
    private let folderKey = "watchedFolderBookmark"
    private let pinKey = "pinnedNames"
    var selected: Frame? { items.first { $0.name == selectedName } }

    init(preferences: UserDefaults = .standard) {
        prefs = preferences
        guard let data = prefs.data(forKey: folderKey) else { return }
        var stale = false
        do {
            let url = try URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI, .withoutMounting], relativeTo: nil, bookmarkDataIsStale: &stale)
            activate(url, samples: false, remember: stale)
        } catch {
            message = "Choose the folder again to reconnect it."
        }
    }

    func chooseFolder() {
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.allowsMultipleSelection = false
        picker.prompt = "Watch folder"
        picker.message = "Show images directly inside this folder."
        if picker.runModal() == .OK, let url = picker.url {
            let chosen = url
            if chosen != folder { prefs.removeObject(forKey: pinKey) }
            activate(chosen, samples: false, remember: true)
        }
    }

    func showSamples() {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("Sample Frames", isDirectory: true) else { return }
        activate(url, samples: true, remember: false)
    }

    func disconnect() {
        watcher?.cancel()
        watcher = nil
        refreshTask?.cancel()
        accessURL?.stopAccessingSecurityScopedResource()
        accessURL = nil
        folder = nil
        folderID = nil
        items = []
        selectedName = nil
        reviewingSamples = false
        readError = false
        busy = false
        message = nil
        pins = []
        prefs.removeObject(forKey: folderKey)
        prefs.removeObject(forKey: pinKey)
    }

    func activate(_ url: URL, samples: Bool, remember: Bool) {
        watcher?.cancel()
        watcher = nil
        refreshTask?.cancel()
        accessURL?.stopAccessingSecurityScopedResource()
        accessURL = url.startAccessingSecurityScopedResource() ? url : nil
        folderID = try? Inbox.identity(of: url)
        folder = url
        selectedName = nil
        items = []
        message = nil
        reviewingSamples = samples
        pins = samples ? [] : Set(prefs.stringArray(forKey: pinKey) ?? [])
        if remember {
            prefs.removeObject(forKey: folderKey)
            do {
                let data = try url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess], includingResourceValuesForKeys: nil, relativeTo: nil)
                prefs.set(data, forKey: folderKey)
            } catch {
                message = "Folder opened for this session. Choose it again after relaunch."
            }
        }
        refresh()
        guard !samples else { return }
        let fd = open(url.path, O_EVTONLY | O_DIRECTORY | O_NOFOLLOW_ANY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename, .delete, .revoke, .attrib], queue: .main)
        source.setEventHandler { [weak self] in
            guard let self, self.folder == url else { return }
            if !source.data.intersection([.rename, .delete, .revoke]).isEmpty {
                self.disconnect()
                self.message = "The watched folder moved or became unavailable. Choose it again."
            } else {
                self.refresh(debounce: true)
            }
        }
        source.setCancelHandler { close(fd) }
        watcher = source
        source.resume()
    }

    func refresh(debounce: Bool = false) {
        guard let folder, let folderID else {
            readError = true
            return
        }
        refreshTask?.cancel()
        refreshTask = Task {
            if debounce {
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard !Task.isCancelled else { return }
            }
            busy = true
            let scan = Task.detached(priority: .userInitiated) { Result { try Inbox.scan(folder, expecting: folderID) } }
            let result = await withTaskCancellationHandler(operation: { await scan.value }, onCancel: { scan.cancel() })
            guard !Task.isCancelled, self.folder == folder else { return }
            busy = false
            switch result {
            case .success(let frames):
                items = frames
                if !frames.contains(where: { $0.name == selectedName }) { selectedName = frames.first?.name }
                readError = false
            case .failure(let error):
                if (error as NSError).code == CocoaError.fileReadTooLarge.rawValue {
                    message = "This folder is too large to scan. Choose a smaller screenshot folder."
                }
                items = []
                selectedName = nil
                readError = true
            }
        }
    }

    func togglePin() {
        guard let selectedName else { return }
        if pins.contains(selectedName) { pins.remove(selectedName) } else { pins.insert(selectedName) }
        if !reviewingSamples { prefs.set(Array(pins).sorted(), forKey: pinKey) }
    }

    func copyImage(to clipboard: NSPasteboard = .general) async -> Bool {
        guard let folder, let frame = selected else { return false }
        let encoded = await Rasterizer.shared.png(frame, folder: folder)
        guard self.folder == folder, selected == frame else { return false }
        guard let data = encoded else {
            message = "Couldn’t copy this image. Check that it opens and is within the size limits."
            return false
        }
        let item = NSPasteboardItem()
        guard item.setData(data, forType: .png) else { return false }
        clipboard.clearContents()
        let copied = clipboard.writeObjects([item])
        if !copied { message = "The clipboard couldn’t accept this image. Try copying again." }
        return copied
    }

    func reveal() {
        reveal(using: NSWorkspace.shared.activateFileViewerSelecting)
    }

    func reveal(using show: ([URL]) -> Void) {
        guard let folder, let frame = selected else { return }
        guard let url = try? Inbox.validatedURL(for: frame, in: folder) else {
            message = "This frame changed or moved. Refresh the inbox and try again."
            return
        }
        show([url])
    }
}
