import AppKit
import SwiftUI

@main
struct VocalCutApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .frame(minWidth: 960, minHeight: 660)
                .background(Theme.window)
                .preferredColorScheme(.light)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1040, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(L("drop.choose")) {
                    NotificationCenter.default.post(name: .vocalCutChooseFiles, object: nil)
                }
                .keyboardShortcut("o", modifiers: .command)
            }
            CommandGroup(replacing: .appSettings) {
                Button(L("titlebar.settings")) { model.showSettings = true }
                    .keyboardShortcut(",", modifiers: .command)
                Divider()
                Button(L("titlebar.openOutput")) { model.openOutputFolder() }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
            }
        }
    }
}

extension Notification.Name {
    static let vocalCutChooseFiles = Notification.Name("vocalcut.chooseFiles")
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Warm paper only — the mockup has no dark variant.
        NSApp.appearance = NSAppearance(named: .aqua)
    }
}
