import SwiftUI

struct EditorView: View {
    let image: NSImage
    let path: String?
    let manager: ScreenshotManager
    
    @State private var selectedTool: EditorTool = .none
    @State private var selectedBackground: BackgroundStyle = .none
    @State private var selectedFormat: ExportFormat = .original
    @State private var cornerRadius: Double = 12
    @State private var shadowIntensity: Double = 0.3
    @State private var padding: Double = 40
    
    var body: some View {
        HSplitView {
            // Canvas
            GeometryReader { geo in
                ZStack {
                    // Background pattern
                    CheckerboardView()
                    
                    // Preview with effects
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            processedImage
                                .frame(maxWidth: geo.size.width * 0.8, maxHeight: geo.size.height * 0.8)
                            Spacer()
                        }
                        Spacer()
                    }
                }
            }
            .frame(minWidth: 400)
            
            // Sidebar
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Tools
                    SidebarSection(title: NSLocalizedString("editor.tools", comment: "")) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 8) {
                            ToolButton(icon: "arrow.up.right", tool: .arrow, selected: $selectedTool)
                            ToolButton(icon: "rectangle", tool: .rectangle, selected: $selectedTool)
                            ToolButton(icon: "circle", tool: .circle, selected: $selectedTool)
                            ToolButton(icon: "textformat", tool: .text, selected: $selectedTool)
                            ToolButton(icon: "scribble.variable", tool: .draw, selected: $selectedTool)
                            ToolButton(icon: "eye.slash.fill", tool: .blur, selected: $selectedTool)
                            ToolButton(icon: "number", tool: .number, selected: $selectedTool)
                        }
                    }
                    
                    Divider()
                    
                    // Background
                    SidebarSection(title: NSLocalizedString("editor.background", comment: "")) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 36))], spacing: 8) {
                            BackgroundButton(style: .none, selected: $selectedBackground)
                            BackgroundButton(style: .gradient1, selected: $selectedBackground)
                            BackgroundButton(style: .gradient2, selected: $selectedBackground)
                            BackgroundButton(style: .gradient3, selected: $selectedBackground)
                            BackgroundButton(style: .gradient4, selected: $selectedBackground)
                            BackgroundButton(style: .solid(.black), selected: $selectedBackground)
                            BackgroundButton(style: .solid(.white), selected: $selectedBackground)
                        }
                    }
                    
                    Divider()
                    
                    // Style
                    SidebarSection(title: NSLocalizedString("editor.style", comment: "")) {
                        VStack(spacing: 12) {
                            SliderRow(label: NSLocalizedString("editor.corners", comment: ""), value: $cornerRadius, range: 0...32)
                            SliderRow(label: NSLocalizedString("editor.shadow", comment: ""), value: $shadowIntensity, range: 0...1)
                            SliderRow(label: NSLocalizedString("editor.padding", comment: ""), value: $padding, range: 0...100)
                        }
                    }
                    
                    Divider()
                    
                    // Format
                    SidebarSection(title: NSLocalizedString("editor.format", comment: "")) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 60))], spacing: 8) {
                            FormatButton(format: .original, selected: $selectedFormat)
                            FormatButton(format: .story, selected: $selectedFormat)
                            FormatButton(format: .square, selected: $selectedFormat)
                            FormatButton(format: .portrait, selected: $selectedFormat)
                            FormatButton(format: .widescreen, selected: $selectedFormat)
                        }
                    }
                    
                    Spacer()
                    
                    // Actions
                    VStack(spacing: 8) {
                        Button(action: copyToClipboard) {
                            Label(NSLocalizedString("action.copyClipboard", comment: ""), systemImage: "doc.on.clipboard")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        
                        Button(action: saveToFile) {
                            Label(NSLocalizedString("action.save", comment: ""), systemImage: "square.and.arrow.down")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    }
                }
                .padding(16)
            }
            .frame(width: 240)
            .background(Color(nsColor: .controlBackgroundColor))
        }
    }
    
    @ViewBuilder
    var processedImage: some View {
        let styled = Image(nsImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .cornerRadius(cornerRadius)
            .shadow(color: .black.opacity(shadowIntensity), radius: 20, x: 0, y: 10)
            .padding(padding)
        
        if selectedBackground == .none {
            styled
        } else {
            styled
                .background(selectedBackground.view)
                .cornerRadius(cornerRadius + 8)
        }
    }
    
    func copyToClipboard() {
        manager.copyToClipboard(image: image)
        // Show feedback
    }
    
    func saveToFile() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "RobShot_\(Int(Date().timeIntervalSince1970)).png"
        
        if panel.runModal() == .OK, let url = panel.url {
            if let tiffData = image.tiffRepresentation,
               let bitmap = NSBitmapImageRep(data: tiffData),
               let pngData = bitmap.representation(using: .png, properties: [:]) {
                try? pngData.write(to: url)
            }
        }
    }
}

// MARK: - Supporting Views

struct CheckerboardView: View {
    var body: some View {
        Canvas { context, size in
            let tileSize: CGFloat = 10
            for row in 0..<Int(size.height / tileSize) + 1 {
                for col in 0..<Int(size.width / tileSize) + 1 {
                    let isEven = (row + col) % 2 == 0
                    let rect = CGRect(x: CGFloat(col) * tileSize, y: CGFloat(row) * tileSize, width: tileSize, height: tileSize)
                    context.fill(Path(rect), with: .color(isEven ? Color(white: 0.15) : Color(white: 0.2)))
                }
            }
        }
    }
}

struct SidebarSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
            content
        }
    }
}

struct SliderRow: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            Slider(value: $value, in: range)
        }
    }
}

// MARK: - Tools

enum EditorTool {
    case none, arrow, rectangle, circle, text, draw, blur, number
}

struct ToolButton: View {
    let icon: String
    let tool: EditorTool
    @Binding var selected: EditorTool
    
    var body: some View {
        Button(action: { selected = tool }) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .frame(width: 44, height: 44)
                .background(selected == tool ? Color.accentColor : Color.secondary.opacity(0.1))
                .foregroundColor(selected == tool ? .white : .primary)
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Backgrounds

enum BackgroundStyle: Equatable {
    case none
    case gradient1, gradient2, gradient3, gradient4
    case solid(Color)
    
    @ViewBuilder
    var view: some View {
        switch self {
        case .none:
            Color.clear
        case .gradient1:
            LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .gradient2:
            LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .gradient3:
            LinearGradient(colors: [.green, .blue], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .gradient4:
            LinearGradient(colors: [.purple, .pink, .orange], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .solid(let color):
            color
        }
    }
    
    var preview: some View {
        Group {
            switch self {
            case .none:
                Image(systemName: "xmark")
                    .foregroundColor(.secondary)
            default:
                view
            }
        }
        .frame(width: 36, height: 36)
        .cornerRadius(6)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
        )
    }
}

struct BackgroundButton: View {
    let style: BackgroundStyle
    @Binding var selected: BackgroundStyle
    
    var body: some View {
        Button(action: { selected = style }) {
            style.preview
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(selected == style ? Color.accentColor : Color.clear, lineWidth: 2)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Export Formats

enum ExportFormat: String, CaseIterable {
    case original = "Original"
    case story = "Story"
    case square = "Square"
    case portrait = "Portrait"
    case widescreen = "16:9"
    
    var displayName: String {
        rawValue
    }
    
    var aspectRatio: CGFloat? {
        switch self {
        case .original: return nil
        case .story: return 9/16
        case .square: return 1
        case .portrait: return 4/5
        case .widescreen: return 16/9
        }
    }
}

struct FormatButton: View {
    let format: ExportFormat
    @Binding var selected: ExportFormat
    
    var body: some View {
        Button(action: { selected = format }) {
            Text(format.displayName)
                .font(.system(size: 10, weight: .medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .frame(minWidth: 60)
                .background(selected == format ? Color.accentColor : Color.secondary.opacity(0.1))
                .foregroundColor(selected == format ? .white : .primary)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
}
