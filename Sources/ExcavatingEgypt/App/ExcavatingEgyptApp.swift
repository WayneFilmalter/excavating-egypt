import SwiftUI
import AppKit
import GameCore

@main
struct ExcavatingEgyptApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Excavating Egypt", id: "main") {
            RootView()
                .frame(minWidth: 1100, minHeight: 700)
        }
        .defaultSize(width: 1280, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appInfo) {
                Button("Save Now") { AppModel.shared.save() }.keyboardShortcut("s")
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // When started with `swift run` there is no app bundle, so ask for a normal window and Dock icon.
        NSApp.setActivationPolicy(.regular)
        // Snapshot runs are automated and must not pull focus away from whatever the user is doing.
        if !DevTools.arguments.contains("--snapshot") { NSApp.activate(ignoringOtherApps: true) }
    }

    func applicationDidBecomeActive(_ notification: Notification) { AppModel.shared.setActive(true) }
    func applicationDidResignActive(_ notification: Notification) { AppModel.shared.setActive(false) }
    func applicationWillTerminate(_ notification: Notification) { AppModel.shared.save() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
