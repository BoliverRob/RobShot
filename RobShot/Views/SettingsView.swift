import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @AppStorage("playSounds") private var playSounds = true
    @AppStorage("showPreview") private var showPreview = true
    @AppStorage("previewDuration") private var previewDuration = 1.5
    @AppStorage("saveToFolder") private var saveToFolder = true
    @AppStorage("defaultMode") private var defaultMode = "snap"
    
    var body: some View {
        TabView {
            GeneralSettingsView(
                launchAtLogin: $launchAtLogin,
                playSounds: $playSounds,
                showPreview: $showPreview,
                previewDuration: $previewDuration,
                saveToFolder: $saveToFolder,
                defaultMode: $defaultMode
            )
            .tabItem {
                Label(NSLocalizedString("settings.general", comment: ""), systemImage: "gear")
            }
            
            ShortcutsSettingsView()
            .tabItem {
                Label(NSLocalizedString("settings.shortcuts", comment: ""), systemImage: "keyboard")
            }
            
            AboutSettingsView()
            .tabItem {
                Label(NSLocalizedString("settings.about", comment: ""), systemImage: "info.circle")
            }
        }
        .frame(width: 450, height: 300)
    }
}

struct GeneralSettingsView: View {
    @Binding var launchAtLogin: Bool
    @Binding var playSounds: Bool
    @Binding var showPreview: Bool
    @Binding var previewDuration: Double
    @Binding var saveToFolder: Bool
    @Binding var defaultMode: String
    
    var body: some View {
        Form {
            Section {
                Toggle(NSLocalizedString("settings.launchAtLogin", comment: ""), isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { newValue in
                        // Register/unregister login item
                    }
                
                Toggle(NSLocalizedString("settings.playSounds", comment: ""), isOn: $playSounds)
            }
            
            Section {
                Toggle(NSLocalizedString("settings.showPreview", comment: ""), isOn: $showPreview)
                
                if showPreview {
                    HStack {
                        Text(NSLocalizedString("settings.previewDuration", comment: ""))
                        Slider(value: $previewDuration, in: 0.5...5, step: 0.5)
                        Text("\(previewDuration, specifier: "%.1f")s")
                            .monospacedDigit()
                            .frame(width: 40)
                    }
                }
                
                Toggle(NSLocalizedString("settings.saveToFolder", comment: ""), isOn: $saveToFolder)
                
                Picker(NSLocalizedString("settings.defaultMode", comment: ""), selection: $defaultMode) {
                    Text(NSLocalizedString("mode.snap", comment: "")).tag("snap")
                    Text(NSLocalizedString("mode.pause", comment: "")).tag("pause")
                }
            }
            
            Section {
                HStack {
                    Text(NSLocalizedString("settings.saveLocation", comment: ""))
                    Spacer()
                    Text("~/Pictures/RobShot")
                        .foregroundColor(.secondary)
                    Button(NSLocalizedString("settings.change", comment: "")) {
                        let panel = NSOpenPanel()
                        panel.canChooseFiles = false
                        panel.canChooseDirectories = true
                        panel.allowsMultipleSelection = false
                        panel.canCreateDirectories = true
                        panel.prompt = "Select"
                        
                        if panel.runModal() == .OK, let url = panel.url {
                            UserDefaults.standard.set(url.path, forKey: "saveLocation")
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct ShortcutsSettingsView: View {
    var body: some View {
        Form {
            Section(header: Text(NSLocalizedString("settings.shortcuts.snap", comment: ""))) {
                ShortcutRow(action: NSLocalizedString("capture.area", comment: ""), shortcut: "⌘⇧1")
                ShortcutRow(action: NSLocalizedString("capture.fullscreen", comment: ""), shortcut: "⌘⇧2")
                ShortcutRow(action: NSLocalizedString("capture.window", comment: ""), shortcut: "⌘⇧W")
            }
            
            Section(header: Text(NSLocalizedString("settings.shortcuts.pause", comment: ""))) {
                ShortcutRow(action: NSLocalizedString("capture.area", comment: "") + " (Edit)", shortcut: "⌘⇧3")
            }
            
            Text(NSLocalizedString("settings.shortcuts.hint", comment: ""))
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct ShortcutRow: View {
    let action: String
    let shortcut: String
    
    var body: some View {
        HStack {
            Text(action)
            Spacer()
            Text(shortcut)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(4)
                .font(.system(.body, design: .monospaced))
        }
    }
}

struct AboutSettingsView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.aperture")
                .font(.system(size: 64))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.blue, .purple],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            
            Text("RobShot")
                .font(.title)
                .fontWeight(.bold)
            
            Text("Version 1.0.0")
                .foregroundColor(.secondary)
            
            Text(NSLocalizedString("about.description", comment: ""))
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            Divider()
                .padding(.horizontal, 40)
            
            Link(destination: URL(string: "https://robboliver.com")!) {
                Label("robboliver.com", systemImage: "globe")
            }
            
            Text("© 2026 Rob Boliver")
                .font(.caption)
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}
