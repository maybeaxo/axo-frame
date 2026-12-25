import SwiftUI

@main
struct FrameApp: App {
    @StateObject private var store = FrameStore()

    var body: some Scene {
        Window("AXO Frame", id: "inbox") {
            InboxView(store: store)
                .frame(minWidth: 790, minHeight: 520)
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1080, height: 690)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Choose Folder…", action: store.chooseFolder)
                    .keyboardShortcut("o")
            }
        }
    }
}
