import SwiftUI
import AppKit

@main
struct ForgeBuilderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("Forge Builder") {
            ContentView()
                .frame(minWidth: 940, minHeight: 620)
                .preferredColorScheme(.dark)
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

enum Palette {
    static let bg = Color(red: 0.055, green: 0.055, blue: 0.065)
    static let panel = Color(red: 0.085, green: 0.085, blue: 0.1)
    static let card = Color(red: 0.12, green: 0.12, blue: 0.14)
    static let stroke = Color.white.opacity(0.07)
    static let accent = Color(red: 1.0, green: 0.42, blue: 0.16)
    static let accent2 = Color(red: 1.0, green: 0.72, blue: 0.2)
    static let good = Color(red: 0.3, green: 0.85, blue: 0.5)
    static let bad = Color(red: 1.0, green: 0.4, blue: 0.4)
    static let dim = Color.white.opacity(0.55)
    static let gradient = LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing)
}
