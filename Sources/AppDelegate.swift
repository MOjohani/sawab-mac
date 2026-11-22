import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private let service = SwapService()

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMainMenu()
        NSApp.servicesProvider = service
        NSUpdateDynamicServices()

        // When macOS launches us only to run the Service, stay invisible.
        if !Self.wasLaunchedAsService() {
            showWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func showWindow() {
        if window == nil {
            let hosting = NSHostingController(rootView: MainView(model: AppModel()))
            let newWindow = NSWindow(contentViewController: hosting)
            newWindow.title = "صواب سواب"
            newWindow.styleMask = [.titled, .closable, .miniaturizable]
            newWindow.isReleasedWhenClosed = false
            newWindow.center()
            window = newWindow
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    /// Reads the 'oapp' Apple Event: macOS marks it with 'svit' when the app is launched to run a Service.
    private static func wasLaunchedAsService() -> Bool {
        let kAEOpenApplicationCode: AEEventID = 0x6F61_7070      // 'oapp'
        let keyAEPropDataCode: AEKeyword = 0x7072_6474           // 'prdt'
        let launchedAsServiceItem: OSType = 0x7376_6974          // 'svit'

        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == kAEOpenApplicationCode,
              let property = event.paramDescriptor(forKeyword: keyAEPropDataCode) else { return false }
        return property.enumCodeValue == launchedAsServiceItem
    }

    private func buildMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "إنهاء صواب سواب", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "تحرير")
        editMenu.addItem(withTitle: "تراجع", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "قص", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "نسخ", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "لصق", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "تحديد الكل", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }
}
