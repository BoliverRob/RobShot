import SwiftUI
import Carbon.HIToolbox

@main
struct RobShotApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            SettingsView()
                .frame(minWidth: 450, minHeight: 300)
        }
    }
}

// Settings Window Controller
class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()
    
    private init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 450, height: 300),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = NSLocalizedString("action.settings", comment: "")
        window.center()
        window.contentView = NSHostingView(rootView: SettingsView())
        super.init(window: window)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func show() {
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    var statusItem: NSStatusItem!
    var popover: NSPopover!
    @Published var screenshotManager: ScreenshotManager!
    @Published var historyManager: HistoryManager!
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide dock icon
        NSApp.setActivationPolicy(.accessory)
        
        // Initialize managers
        historyManager = HistoryManager()
        screenshotManager = ScreenshotManager(historyManager: historyManager)
        
        // Setup menu bar
        setupMenuBar()
        
        // Register global hotkeys
        registerHotkeys()
    }
    
    func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "camera.aperture", accessibilityDescription: "RobShot")
            button.action = #selector(togglePopover)
        }
        
        popover = NSPopover()
        popover.contentSize = NSSize(width: 320, height: 480)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: MainMenuView()
                .environmentObject(self)
                .environmentObject(screenshotManager)
                .environmentObject(historyManager)
        )
    }
    
    @objc func togglePopover() {
        if let button = statusItem.button {
            if popover.isShown {
                popover.performClose(nil)
            } else {
                popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }
    
    func closePopover() {
        popover.performClose(nil)
    }
    
    func registerHotkeys() {
        // Using NSEvent for global monitoring
        NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // ⌘⇧1 - Snap mode (area)
            if event.modifierFlags.contains([.command, .shift]) && event.keyCode == 18 {
                self?.screenshotManager.captureArea(mode: .snap)
            }
            // ⌘⇧2 - Snap mode (fullscreen)
            if event.modifierFlags.contains([.command, .shift]) && event.keyCode == 19 {
                self?.screenshotManager.captureFullScreen(mode: .snap)
            }
            // ⌘⇧3 - Pause mode (area)
            if event.modifierFlags.contains([.command, .shift]) && event.keyCode == 20 {
                self?.screenshotManager.captureArea(mode: .pause)
            }
        }
    }
}
