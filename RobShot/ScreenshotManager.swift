import AppKit
import SwiftUI

enum CaptureMode {
    case snap    // Quick: preview 0.5s → clipboard
    case pause   // Edit: opens editor
}

class ScreenshotManager: ObservableObject {
    @Published var lastCapture: NSImage?
    @Published var isShowingPreview = false
    
    private var historyManager: HistoryManager
    private var previewWindow: PreviewWindow?
    
    init(historyManager: HistoryManager) {
        self.historyManager = historyManager
    }
    
    // MARK: - Capture Methods
    
    func captureArea(mode: CaptureMode) {
        let tempPath = NSTemporaryDirectory() + "robshot_\(Date().timeIntervalSince1970).png"
        
        let task = Process()
        task.launchPath = "/usr/sbin/screencapture"
        task.arguments = ["-i", "-s", tempPath] // Interactive selection
        
        task.terminationHandler = { [weak self] process in
            guard process.terminationStatus == 0 else { return }
            self?.processCapture(path: tempPath, mode: mode)
        }
        
        try? task.run()
    }
    
    func captureFullScreen(mode: CaptureMode) {
        let tempPath = NSTemporaryDirectory() + "robshot_\(Date().timeIntervalSince1970).png"
        
        let task = Process()
        task.launchPath = "/usr/sbin/screencapture"
        task.arguments = ["-x", tempPath] // Silent fullscreen
        
        task.terminationHandler = { [weak self] process in
            guard process.terminationStatus == 0 else { return }
            self?.processCapture(path: tempPath, mode: mode)
        }
        
        try? task.run()
    }
    
    func captureWindow(mode: CaptureMode) {
        let tempPath = NSTemporaryDirectory() + "robshot_\(Date().timeIntervalSince1970).png"
        
        let task = Process()
        task.launchPath = "/usr/sbin/screencapture"
        task.arguments = ["-i", "-w", tempPath] // Window selection
        
        task.terminationHandler = { [weak self] process in
            guard process.terminationStatus == 0 else { return }
            self?.processCapture(path: tempPath, mode: mode)
        }
        
        try? task.run()
    }
    
    // MARK: - Process Capture
    
    private func processCapture(path: String, mode: CaptureMode) {
        guard let image = NSImage(contentsOfFile: path) else { return }
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            self.lastCapture = image
            
            // Save to history
            let savedPath = self.historyManager.saveCapture(image: image)
            
            switch mode {
            case .snap:
                // Copy to clipboard immediately
                self.copyToClipboard(image: image)
                // Show quick preview
                self.showSnapPreview(image: image, path: savedPath)
                
            case .pause:
                // Open editor
                self.openEditor(image: image, path: savedPath)
            }
        }
        
        // Clean temp file
        try? FileManager.default.removeItem(atPath: path)
    }
    
    // MARK: - Clipboard
    
    func copyToClipboard(image: NSImage) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([image])
    }
    
    // MARK: - Preview
    
    private func showSnapPreview(image: NSImage, path: String?) {
        // Create floating preview window
        previewWindow = PreviewWindow(image: image, path: path, manager: self)
        previewWindow?.show()
        
        // Auto-dismiss after 4s (gives time to click Edit)
        previewWindow?.startDismissTimer(seconds: 4.0)
    }
    
    func openEditor(image: NSImage, path: String?) {
        let editorWindow = EditorWindow(image: image, path: path, manager: self)
        editorWindow.show()
    }
}

// MARK: - Preview Window

class PreviewWindow: NSWindow {
    private var manager: ScreenshotManager
    private var imagePath: String?
    private var dismissTimer: Timer?
    
    init(image: NSImage, path: String?, manager: ScreenshotManager) {
        self.manager = manager
        self.imagePath = path
        
        // Calculate size (max 300px wide, maintain aspect ratio)
        let maxWidth: CGFloat = 300
        let ratio = image.size.height / image.size.width
        let width = min(image.size.width, maxWidth)
        let height = width * ratio
        
        // Position in bottom-right corner
        let screenFrame = NSScreen.main?.visibleFrame ?? .zero
        let windowFrame = NSRect(
            x: screenFrame.maxX - width - 20,
            y: screenFrame.minY + 20,
            width: width,
            height: height + 60
        )
        
        super.init(
            contentRect: windowFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        
        self.isOpaque = false
        self.backgroundColor = .clear
        self.level = .floating
        self.hasShadow = true
        self.isMovableByWindowBackground = false
        self.acceptsMouseMovedEvents = true
        self.ignoresMouseEvents = false
        
        let contentView = NSHostingView(rootView: PreviewView(image: image, onDismiss: { [weak self] in
            self?.dismiss()
        }, onEdit: { [weak self] in
            self?.dismissTimer?.invalidate()
            self?.dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                manager.openEditor(image: image, path: path)
            }
        }))
        
        contentView.wantsLayer = true
        self.contentView = contentView
    }
    
    func show() {
        self.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: false)
        
        // Animate in
        self.alphaValue = 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            self.animator().alphaValue = 1
        }
    }
    
    func startDismissTimer(seconds: Double) {
        dismissTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            self?.dismiss()
        }
    }
    
    func dismiss() {
        dismissTimer?.invalidate()
        dismissTimer = nil
        
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            self.animator().alphaValue = 0
        }, completionHandler: {
            self.orderOut(nil)
        })
    }
}

struct PreviewView: View {
    let image: NSImage
    let onDismiss: () -> Void
    let onEdit: () -> Void
    
    @State private var isHoveringEdit = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Image (click to dismiss)
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .cornerRadius(8)
                .onTapGesture {
                    onDismiss()
                }
            
            // Actions bar
            HStack(spacing: 12) {
                Label(NSLocalizedString("action.copied", comment: "Copied!"), systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.green)
                
                Spacer()
                
                Button(action: {
                    onEdit()
                }) {
                    Label(NSLocalizedString("action.edit", comment: "Edit"), systemImage: "pencil")
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(isHoveringEdit ? Color.accentColor : Color.secondary.opacity(0.2))
                        .foregroundColor(isHoveringEdit ? .white : .primary)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    isHoveringEdit = hovering
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }
}

// MARK: - Editor Window (Placeholder)

class EditorWindow: NSWindow {
    init(image: NSImage, path: String?, manager: ScreenshotManager) {
        let windowFrame = NSRect(x: 0, y: 0, width: 800, height: 600)
        
        super.init(
            contentRect: windowFrame,
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        
        self.title = NSLocalizedString("editor.title", comment: "")
        self.center()
        
        let contentView = NSHostingView(rootView: EditorView(image: image, path: path, manager: manager))
        self.contentView = contentView
    }
    
    func show() {
        self.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
