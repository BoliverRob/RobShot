# RobShot 📸

> Lightning-fast screenshots for developers and creators

A beautiful, blazingly fast screenshot tool for macOS with a focus on speed and developer workflow.

## ✨ Features

### ⚡ Snap Mode (Default)
- Capture → 0.5s preview → clipboard instantly
- Zero friction workflow
- Perfect for rapid documentation

### ✋ Pause Mode
- Capture → opens editor
- Add arrows, blur, backgrounds
- Export in multiple formats

### 🎨 Editor
- **Tools:** Arrows, rectangles, circles, text, blur, numbered steps
- **Backgrounds:** Beautiful gradients or solid colors
- **Style:** Rounded corners, shadows, padding
- **Formats:** Original, Story (9:16), Square, Portrait (4:5), Widescreen (16:9)

### 📁 Smart History
- Auto-saves to `~/Pictures/RobShot/YYYY-MM-DD/`
- Quick access from menu bar
- Copy or re-edit any capture

### 🌍 Languages
- English
- Português (Brasil)

## ⌨️ Shortcuts

| Action | Shortcut |
|--------|----------|
| Capture Area (Snap) | ⌘⇧1 |
| Capture Fullscreen (Snap) | ⌘⇧2 |
| Capture Window (Snap) | ⌘⇧W |
| Capture Area (Edit) | ⌘⇧3 |

## 🚀 Getting Started

1. Open `RobShot.xcodeproj` in Xcode
2. Press ⌘R to build and run
3. Grant Screen Recording permission when prompted
4. Click the 📷 icon in your menu bar

## 📋 Requirements

- macOS 13.0 (Ventura) or later
- Xcode 15.0 or later

## 🏗️ Project Structure

```
RobShot/
├── RobShotApp.swift          # App entry point & menu bar setup
├── ScreenshotManager.swift   # Capture logic & preview
├── HistoryManager.swift      # History & file management
├── Views/
│   ├── MainMenuView.swift    # Menu bar popover UI
│   ├── EditorView.swift      # Screenshot editor
│   └── SettingsView.swift    # Preferences window
├── Resources/
│   ├── en.lproj/            # English strings
│   └── pt-BR.lproj/         # Portuguese strings
├── Info.plist
└── RobShot.entitlements
```

## 📝 License

© 2026 Rob Boliver. All rights reserved.

---

Made with ❤️ for creators who value speed.
