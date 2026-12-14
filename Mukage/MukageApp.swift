import AppKit
import SwiftUI

@main
struct MukageApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menubarController: MenubarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        menubarController = MenubarController()
    }

    func applicationWillTerminate(_ notification: Notification) {
        menubarController?.tearDown()
    }
}
