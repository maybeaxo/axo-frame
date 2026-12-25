# AXO Frame

A local screenshot inbox for macOS. Choose the folder where you save screenshots, browse a contact sheet, and copy a full-resolution image straight into your next message.

[Русский](README.ru.md)

![AXO Frame showing six original geometric sample images and the selected image in the preview pane](Docs/inbox.png)

## Open the app

Requires macOS 13 or later and a Swift 5.9+ toolchain. Build for your Mac with no third-party packages.

```sh
./build_app.sh
open "dist/AXO Frame.app"
```

Choose **Try sample inbox** to explore six original studies. Choose **Choose folder…** to watch your own folder. New images appear while the app is running. To stop watching, open the folder menu and choose **Disconnect Folder**.

| Action | Shortcut |
| --- | --- |
| Choose folder | ⌘O |
| Copy selected image as PNG | ⌘C |
| Show in Finder | ⇧⌘R |
| Pin or unpin | ⇧⌘P |
| Refresh | ⌘R |

## Folder access

The sandboxed app begins with folder access off. It remembers one explicitly chosen folder using a read-only security-scoped bookmark. Desktop requires the same opt-in. The app lists regular PNG, JPEG, HEIC and TIFF files directly inside that folder, skips symbolic links, and sorts by modification time. Pins stay in local preferences. Images stay in place. Copy writes to the macOS clipboard.

The inbox shows up to 1,500 recent images. A scan stops at 50,000 entries or four seconds. Preview accepts images up to 64 MiB and 64 megapixels, with a 32,768-pixel side limit. Copy preserves image dimensions up to 25 megapixels.

## Verify

```sh
swift test
```

Tests cover sorting, extensions, folder boundaries, stale files, live updates, pinning, original-size copy to a private test clipboard, native view rendering, and the URL handed to Finder. Public previews use only generated fixtures. [First-launch preview](Docs/welcome.png)

MIT licensed. The build script signs the local app ad hoc.
