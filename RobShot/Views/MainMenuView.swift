import SwiftUI

struct MainMenuView: View {
    @EnvironmentObject var appDelegate: AppDelegate
    @EnvironmentObject var screenshotManager: ScreenshotManager
    @EnvironmentObject var historyManager: HistoryManager
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HeaderView()
            
            Divider()
            
            // Quick Actions
            QuickActionsView()
            
            Divider()
            
            // History
            HistoryListView()
            
            Divider()
            
            // Footer
            FooterView()
        }
        .frame(width: 320)
    }
}

// MARK: - Header

struct HeaderView: View {
    var body: some View {
        HStack {
            Image(systemName: "camera.aperture")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.blue, .purple],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            
            VStack(alignment: .leading, spacing: 2) {
                Text("RobShot")
                    .font(.system(size: 16, weight: .bold))
                Text(NSLocalizedString("app.tagline", comment: ""))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Text("v1.0")
                .font(.system(size: 10))
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(4)
        }
        .padding(16)
    }
}

// MARK: - Quick Actions

struct QuickActionsView: View {
    @EnvironmentObject var appDelegate: AppDelegate
    @EnvironmentObject var screenshotManager: ScreenshotManager
    
    var body: some View {
        VStack(spacing: 8) {
            Text(NSLocalizedString("capture.title", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            HStack(spacing: 10) {
                CaptureButton(
                    icon: "rectangle.dashed",
                    title: NSLocalizedString("capture.area", comment: ""),
                    shortcut: "⌘⇧1",
                    color: .blue
                ) {
                    appDelegate.closePopover()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        screenshotManager.captureArea(mode: .snap)
                    }
                }
                
                CaptureButton(
                    icon: "rectangle.inset.filled",
                    title: NSLocalizedString("capture.window", comment: ""),
                    shortcut: "⌘⇧W",
                    color: .purple
                ) {
                    appDelegate.closePopover()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        screenshotManager.captureWindow(mode: .snap)
                    }
                }
                
                CaptureButton(
                    icon: "rectangle.on.rectangle",
                    title: NSLocalizedString("capture.fullscreen", comment: ""),
                    shortcut: "⌘⇧2",
                    color: .green
                ) {
                    appDelegate.closePopover()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        screenshotManager.captureFullScreen(mode: .snap)
                    }
                }
            }
            
            // Pause mode button
            Button(action: {
                appDelegate.closePopover()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    screenshotManager.captureArea(mode: .pause)
                }
            }) {
                HStack {
                    Image(systemName: "pause.circle.fill")
                        .foregroundColor(.orange)
                    Text(NSLocalizedString("mode.pause.button", comment: ""))
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text("⌘⇧E")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(8)
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
            
            // Mode description
            HStack {
                Image(systemName: "bolt.fill")
                    .foregroundColor(.yellow)
                    .font(.system(size: 10))
                Text(NSLocalizedString("mode.snap.description", comment: ""))
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            .padding(.top, 4)
        }
        .padding(16)
    }
}

struct CaptureButton: View {
    let icon: String
    let title: String
    let shortcut: String
    let color: Color
    let action: () -> Void
    
    @State private var isHovered = false
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundColor(isHovered ? .white : color)
                
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(isHovered ? .white.opacity(0.9) : .primary)
                
                Text(shortcut)
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundColor(isHovered ? .white.opacity(0.7) : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isHovered ? color : Color.secondary.opacity(0.1))
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - History List

struct HistoryListView: View {
    @EnvironmentObject var historyManager: HistoryManager
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(NSLocalizedString("history.title", comment: ""))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Button(action: { historyManager.openCapturesFolder() }) {
                    Image(systemName: "folder")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help(NSLocalizedString("history.openFolder", comment: ""))
            }
            
            if historyManager.captures.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text(NSLocalizedString("history.empty", comment: ""))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(historyManager.captures.prefix(10)) { item in
                            HistoryItemView(item: item)
                        }
                    }
                }
                .frame(maxHeight: 200)
            }
        }
        .padding(16)
    }
}

struct HistoryItemView: View {
    let item: CaptureItem
    @EnvironmentObject var historyManager: HistoryManager
    @EnvironmentObject var screenshotManager: ScreenshotManager
    @State private var isHovered = false
    
    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail
            if let thumbnail = item.thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 48, height: 36)
                    .cornerRadius(6)
                    .clipped()
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.secondary.opacity(0.2))
                    .frame(width: 48, height: 36)
            }
            
            // Info
            VStack(alignment: .leading, spacing: 2) {
                Text(timeAgo(from: item.date))
                    .font(.system(size: 12, weight: .medium))
                Text("\(item.width) × \(item.height)")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // Actions (visible on hover)
            if isHovered {
                HStack(spacing: 8) {
                    Button(action: {
                        if let img = item.thumbnail {
                            screenshotManager.copyToClipboard(image: img)
                        }
                    }) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.plain)
                    .help(NSLocalizedString("action.copy", comment: ""))
                    
                    Button(action: {
                        historyManager.openInFinder(item)
                    }) {
                        Image(systemName: "folder")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.plain)
                    .help(NSLocalizedString("action.showInFinder", comment: ""))
                }
                .foregroundColor(.secondary)
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isHovered ? Color.secondary.opacity(0.1) : Color.clear)
        )
        .onHover { hovering in
            isHovered = hovering
        }
    }
    
    func timeAgo(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

// MARK: - Footer

struct FooterView: View {
    var body: some View {
        HStack {
            Button(action: {
                NSApp.terminate(nil)
            }) {
                Label(NSLocalizedString("action.quit", comment: ""), systemImage: "power")
                    .font(.system(size: 11))
            }
            .buttonStyle(.plain)
            .foregroundColor(.secondary)
            
            Spacer()
            
            Button(action: {
                SettingsWindowController.shared.show()
            }) {
                Label(NSLocalizedString("action.settings", comment: ""), systemImage: "gear")
                    .font(.system(size: 11))
            }
            .buttonStyle(.plain)
            .foregroundColor(.secondary)
        }
        .padding(12)
    }
}
