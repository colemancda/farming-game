#if os(macOS)
import AppKit
import FarmScene
import SpriteKit

/// A window with the farm in it. The saved farm is opened if there is one;
/// "New Farm…" (⌘N) starts over.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private var view: SKView?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMenu()
        if let icon = FarmScene.appIcon {
            NSApp.applicationIconImage = NSImage(cgImage: icon, size: NSSize(width: 512, height: 512))
        }
        let scene = SaveStore.load().map { FarmScene(game: $0) } ?? Self.newFarm()
        let size = CGSize(width: scene.size.width * 1.5, height: scene.size.height * 1.5)
        let view = SKView(frame: CGRect(origin: .zero, size: size))
        view.ignoresSiblingOrder = true
        view.presentScene(scene)

        let window = NSWindow(
            contentRect: view.frame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Farming Game"
        window.contentView = view
        window.contentAspectRatio = size
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
        self.view = view
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    private static func newFarm() -> FarmScene {
        FarmScene(seed: UInt64(Date().timeIntervalSince1970 * 1000))
    }

    @objc private func startNewFarm(_ sender: Any?) {
        let alert = NSAlert()
        alert.messageText = "Start a new farm?"
        alert.informativeText = "The farm you have now will be lost."
        alert.addButton(withTitle: "New Farm")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        SaveStore.delete()
        view?.presentScene(Self.newFarm())
        window?.makeFirstResponder(view)
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let appItem = NSMenuItem()
        menu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About Farming Game",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Farming Game", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let fileItem = NSMenuItem()
        menu.addItem(fileItem)
        let fileMenu = NSMenu(title: "Farm")
        let newItem = fileMenu.addItem(withTitle: "New Farm…", action: #selector(startNewFarm(_:)), keyEquivalent: "n")
        newItem.target = self
        fileMenu.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileItem.submenu = fileMenu

        let soundItem = NSMenuItem()
        menu.addItem(soundItem)
        let soundMenu = NSMenu(title: "Sound")
        let musicItem = soundMenu.addItem(withTitle: "Music", action: #selector(toggleMusic(_:)), keyEquivalent: "")
        musicItem.target = self
        musicItem.state = SoundBoard.shared.musicEnabled ? .on : .off
        let effectsItem = soundMenu.addItem(withTitle: "Sound Effects", action: #selector(toggleEffects(_:)), keyEquivalent: "")
        effectsItem.target = self
        effectsItem.state = SoundBoard.shared.effectsEnabled ? .on : .off
        soundItem.submenu = soundMenu
        return menu
    }

    @objc private func toggleMusic(_ sender: NSMenuItem) {
        SoundBoard.shared.musicEnabled.toggle()
        sender.state = SoundBoard.shared.musicEnabled ? .on : .off
    }

    @objc private func toggleEffects(_ sender: NSMenuItem) {
        SoundBoard.shared.effectsEnabled.toggle()
        sender.state = SoundBoard.shared.effectsEnabled ? .on : .off
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
#endif
