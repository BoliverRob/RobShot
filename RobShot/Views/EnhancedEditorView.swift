import SwiftUI
import CoreGraphics

struct EnhancedEditorView: View {
    let result: CaptureResult
    let path: String?
    let manager: ScreenshotManagerV2
    
    @StateObject private var canvasViewModel = CanvasViewModel()
    @StateObject private var aiAssistant = AIAssistantManager()
    
    @State private var selectedTool: EditorTool = .none
    @State private var selectedBackground: BackgroundStyle = .none
    @State private var selectedFormat: ExportFormat = .original
    @State private var cornerRadius: Double = 12
    @State private var shadowIntensity: Double = 0.3
    @State private var padding: Double = 40
    @State private var showingSensitiveDataWarning = false
    @State private var isExporting = false
    
    var body: some View {
        GeometryReader { geometry in
            HSplitView {
                // Enhanced Canvas
                ZStack {
                    CheckerboardView()
                    
                    EnhancedCanvasView(
                        image: result.image,
                        viewModel: canvasViewModel,
                        selectedTool: $selectedTool
                    )
                    .clipped()
                    
                    // AI Suggestions Overlay
                    if aiAssistant.hasSuggestions {
                        AISuggestionsOverlay(assistant: aiAssistant)
                    }
                    
                    // Sensitive Data Warning
                    if showingSensitiveDataWarning {
                        SensitiveDataWarningView(
                            regions: result.sensitiveData ?? [],
                            onDismiss: { showingSensitiveDataWarning = false }
                        )
                    }
                }
                .frame(minWidth: 500)
                
                // Enhanced Sidebar
                EnhancedSidebar(
                    result: result,
                    selectedTool: $selectedTool,
                    selectedBackground: $selectedBackground,
                    selectedFormat: $selectedFormat,
                    cornerRadius: $cornerRadius,
                    shadowIntensity: $shadowIntensity,
                    padding: $padding,
                    canvasViewModel: canvasViewModel,
                    aiAssistant: aiAssistant,
                    onCopy: copyToClipboard,
                    onSave: saveToFile,
                    onExport: exportWithOptions,
                    onShowSensitiveWarning: { showingSensitiveDataWarning = true }
                )
                .frame(width: 280)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                // Quick Actions
                Button(action: { canvasViewModel.undo() }) {
                    Image(systemName: "arrow.uturn.backward")
                }
                .disabled(!canvasViewModel.canUndo)
                .keyboardShortcut("z", modifiers: .command)
                
                Button(action: { canvasViewModel.redo() }) {
                    Image(systemName: "arrow.uturn.forward")
                }
                .disabled(!canvasViewModel.canRedo)
                .keyboardShortcut("z", modifiers: [.command, .shift])
                
                Divider()
                
                Button(action: copyToClipboard) {
                    Label("Copy", systemImage: "doc.on.clipboard")
                }
                .keyboardShortcut("c", modifiers: .command)
                
                Button(action: saveToFile) {
                    Label("Save", systemImage: "square.and.arrow.down")
                }
                .keyboardShortcut("s", modifiers: .command)
            }
        }
        .onAppear {
            analyzeCaptureForSuggestions()
        }
    }
    
    private func analyzeCaptureForSuggestions() {
        Task {
            await aiAssistant.analyzeCaptureResult(result)
        }
    }
    
    private func copyToClipboard() {
        let finalImage = renderFinalImage()
        manager.copyToClipboard(image: finalImage)
    }
    
    private func saveToFile() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png, .jpeg, .pdf]
        panel.nameFieldStringValue = "RobShot_Enhanced_\\(Int(Date().timeIntervalSince1970))"
        
        if panel.runModal() == .OK, let url = panel.url {
            let finalImage = renderFinalImage()
            saveImage(finalImage, to: url)
        }
    }
    
    private func exportWithOptions() {
        isExporting = true
        // Show export options sheet
    }
    
    private func renderFinalImage() -> NSImage {
        // Combine original image with annotations
        let size = result.image.size
        let finalImage = NSImage(size: size)
        
        finalImage.lockFocus()
        
        // Draw background if selected
        if selectedBackground != .none {
            // Draw background
        }
        
        // Draw original image with effects
        result.image.draw(at: .zero, from: .zero, operation: .sourceOver, fraction: 1.0)
        
        // Draw annotations from canvas
        canvasViewModel.renderAnnotations(in: NSRect(origin: .zero, size: size))
        
        finalImage.unlockFocus()
        
        return finalImage
    }
    
    private func saveImage(_ image: NSImage, to url: URL) {
        guard let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData) else { return }
        
        let fileExtension = url.pathExtension.lowercased()
        let imageData: Data?
        
        switch fileExtension {
        case "png":
            imageData = bitmap.representation(using: .png, properties: [:])
        case "jpg", "jpeg":
            imageData = bitmap.representation(using: .jpeg, properties: [.compressionQuality: 0.9])
        default:
            imageData = bitmap.representation(using: .png, properties: [:])
        }
        
        try? imageData?.write(to: url)
    }
}

// MARK: - Enhanced Canvas

@MainActor
class CanvasViewModel: ObservableObject {
    @Published var annotations: [CanvasAnnotation] = []
    @Published var canUndo = false
    @Published var canRedo = false
    
    private var undoStack: [CanvasState] = []
    private var redoStack: [CanvasState] = []
    
    func addAnnotation(_ annotation: CanvasAnnotation) {
        saveCurrentState()
        annotations.append(annotation)
        updateUndoRedoState()
    }
    
    func removeAnnotation(at index: Int) {
        guard annotations.indices.contains(index) else { return }
        saveCurrentState()
        annotations.remove(at: index)
        updateUndoRedoState()
    }
    
    func undo() {
        guard canUndo, let state = undoStack.popLast() else { return }
        redoStack.append(CanvasState(annotations: annotations))
        annotations = state.annotations
        updateUndoRedoState()
    }
    
    func redo() {
        guard canRedo, let state = redoStack.popLast() else { return }
        undoStack.append(CanvasState(annotations: annotations))
        annotations = state.annotations
        updateUndoRedoState()
    }
    
    func renderAnnotations(in rect: NSRect) {
        for annotation in annotations {
            annotation.render(in: rect)
        }
    }
    
    private func saveCurrentState() {
        undoStack.append(CanvasState(annotations: annotations))
        redoStack.removeAll()
        
        // Limit undo stack size
        if undoStack.count > 50 {
            undoStack.removeFirst()
        }
    }
    
    private func updateUndoRedoState() {
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
    }
}

struct CanvasState {
    let annotations: [CanvasAnnotation]
}

protocol CanvasAnnotation: Identifiable {
    func render(in rect: NSRect)
}

struct ArrowAnnotation: CanvasAnnotation {
    let id = UUID()
    let startPoint: CGPoint
    let endPoint: CGPoint
    let color: NSColor
    let strokeWidth: CGFloat
    
    func render(in rect: NSRect) {
        let path = NSBezierPath()
        path.move(to: startPoint)
        path.line(to: endPoint)
        path.lineWidth = strokeWidth
        color.setStroke()
        path.stroke()
        
        // Add arrowhead
        let arrowHead = createArrowHead(from: startPoint, to: endPoint)
        arrowHead.lineWidth = strokeWidth
        color.setFill()
        arrowHead.fill()
    }
    
    private func createArrowHead(from start: CGPoint, to end: CGPoint) -> NSBezierPath {
        let arrowLength: CGFloat = 15
        let arrowAngle: CGFloat = 0.5
        
        let angle = atan2(end.y - start.y, end.x - start.x)
        let arrowPoint1 = CGPoint(
            x: end.x - arrowLength * cos(angle - arrowAngle),
            y: end.y - arrowLength * sin(angle - arrowAngle)
        )
        let arrowPoint2 = CGPoint(
            x: end.x - arrowLength * cos(angle + arrowAngle),
            y: end.y - arrowLength * sin(angle + arrowAngle)
        )
        
        let path = NSBezierPath()
        path.move(to: end)
        path.line(to: arrowPoint1)
        path.line(to: arrowPoint2)
        path.close()
        
        return path
    }
}

struct TextAnnotation: CanvasAnnotation {
    let id = UUID()
    let position: CGPoint
    let text: String
    let font: NSFont
    let color: NSColor
    let backgroundColor: NSColor?
    
    func render(in rect: NSRect) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color
        ]
        
        let attributedString = NSAttributedString(string: text, attributes: attributes)
        let textRect = CGRect(origin: position, size: attributedString.size())
        
        // Draw background if specified
        if let bgColor = backgroundColor {
            bgColor.setFill()
            NSBezierPath(rect: textRect.insetBy(dx: -4, dy: -2)).fill()
        }
        
        attributedString.draw(in: textRect)
    }
}

struct EnhancedCanvasView: NSViewRepresentable {
    let image: NSImage
    let viewModel: CanvasViewModel
    @Binding var selectedTool: EditorTool
    
    func makeNSView(context: Context) -> CanvasNSView {
        let view = CanvasNSView(image: image, viewModel: viewModel)
        view.selectedTool = selectedTool
        return view
    }
    
    func updateNSView(_ nsView: CanvasNSView, context: Context) {
        nsView.selectedTool = selectedTool
    }
}

class CanvasNSView: NSView {
    let image: NSImage
    let viewModel: CanvasViewModel
    var selectedTool: EditorTool = .none
    
    private var isDrawing = false
    private var currentPath: NSBezierPath?
    private var startPoint: CGPoint = .zero
    
    init(image: NSImage, viewModel: CanvasViewModel) {
        self.image = image
        self.viewModel = viewModel
        super.init(frame: .zero)
        
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        
        // Draw image
        image.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1.0)
        
        // Draw annotations
        viewModel.renderAnnotations(in: bounds)
        
        // Draw current drawing if any
        if let path = currentPath {
            NSColor.systemBlue.setStroke()
            path.lineWidth = 3.0
            path.stroke()
        }
    }
    
    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        
        let location = convert(event.locationInWindow, from: nil)
        startPoint = location
        isDrawing = true
        
        switch selectedTool {
        case .draw:
            currentPath = NSBezierPath()
            currentPath?.move(to: location)
        default:
            break
        }
    }
    
    override func mouseDragged(with event: NSEvent) {
        super.mouseDragged(with: event)
        
        guard isDrawing else { return }
        
        let location = convert(event.locationInWindow, from: nil)
        
        switch selectedTool {
        case .draw:
            currentPath?.line(to: location)
            needsDisplay = true
        default:
            break
        }
    }
    
    override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)
        
        guard isDrawing else { return }
        isDrawing = false
        
        let location = convert(event.locationInWindow, from: nil)
        
        switch selectedTool {
        case .arrow:
            let arrow = ArrowAnnotation(
                startPoint: startPoint,
                endPoint: location,
                color: .systemBlue,
                strokeWidth: 3.0
            )
            viewModel.addAnnotation(arrow)
            
        case .text:
            let text = TextAnnotation(
                position: location,
                text: "Text",
                font: .systemFont(ofSize: 16, weight: .medium),
                color: .controlTextColor,
                backgroundColor: .controlBackgroundColor
            )
            viewModel.addAnnotation(text)
            
        default:
            break
        }
        
        currentPath = nil
        needsDisplay = true
    }
}

// MARK: - Enhanced Sidebar

struct EnhancedSidebar: View {
    let result: CaptureResult
    @Binding var selectedTool: EditorTool
    @Binding var selectedBackground: BackgroundStyle
    @Binding var selectedFormat: ExportFormat
    @Binding var cornerRadius: Double
    @Binding var shadowIntensity: Double
    @Binding var padding: Double
    
    let canvasViewModel: CanvasViewModel
    let aiAssistant: AIAssistantManager
    
    let onCopy: () -> Void
    let onSave: () -> Void
    let onExport: () -> Void
    let onShowSensitiveWarning: () -> Void
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // AI Suggestions
                if aiAssistant.hasSuggestions {
                    AISuggestionsSection(assistant: aiAssistant)
                    Divider()
                }
                
                // Sensitive Data Alert
                if let sensitiveData = result.sensitiveData, !sensitiveData.isEmpty {
                    SensitiveDataAlert(
                        count: sensitiveData.count,
                        onShowDetails: onShowSensitiveWarning
                    )
                    Divider()
                }
                
                // OCR Results
                if let ocrText = result.ocrText, !ocrText.isEmpty {
                    OCRSection(text: ocrText)
                    Divider()
                }
                
                // Enhanced Tools
                EnhancedToolsSection(selectedTool: $selectedTool)
                Divider()
                
                // Smart Templates (if AI suggests any)
                if aiAssistant.hasTemplates {
                    SmartTemplatesSection(assistant: aiAssistant)
                    Divider()
                }
                
                // Background & Style
                BackgroundStyleSection(
                    selectedBackground: $selectedBackground,
                    cornerRadius: $cornerRadius,
                    shadowIntensity: $shadowIntensity,
                    padding: $padding
                )
                Divider()
                
                // Export Options
                ExportSection(
                    selectedFormat: $selectedFormat,
                    onCopy: onCopy,
                    onSave: onSave,
                    onExport: onExport
                )
                
                Spacer()
            }
            .padding(16)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }
}

// MARK: - AI Assistant Manager

@MainActor
class AIAssistantManager: ObservableObject {
    @Published var suggestions: [AISuggestion] = []
    @Published var templates: [SmartTemplate] = []
    @Published var isAnalyzing = false
    
    var hasSuggestions: Bool { !suggestions.isEmpty }
    var hasTemplates: Bool { !templates.isEmpty }
    
    func analyzeCaptureResult(_ result: CaptureResult) async {
        isAnalyzing = true
        
        // Simulate AI analysis
        await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
        
        // Generate suggestions based on capture content
        var newSuggestions: [AISuggestion] = []
        
        if let ocrText = result.ocrText {
            // Code detection
            if ocrText.contains("function") || ocrText.contains("class") || ocrText.contains("import") {
                newSuggestions.append(.codeTemplate)
                templates.append(.codeSnippet)
            }
            
            // Error detection
            if ocrText.lowercased().contains("error") || ocrText.lowercased().contains("exception") {
                newSuggestions.append(.highlightError)
                templates.append(.errorReport)
            }
            
            // UI/Design detection
            if ocrText.contains("Button") || ocrText.contains("TextField") {
                newSuggestions.append(.designTemplate)
                templates.append(.uiMockup)
            }
        }
        
        // Image analysis suggestions
        if result.image.size.width > result.image.size.height {
            newSuggestions.append(.cropToFocus)
        }
        
        suggestions = newSuggestions
        isAnalyzing = false
    }
}

enum AISuggestion {
    case cropToFocus
    case highlightError  
    case codeTemplate
    case designTemplate
    case addCallouts
    case improveReadability
    
    var title: String {
        switch self {
        case .cropToFocus: return "Crop to focus area"
        case .highlightError: return "Highlight error message"
        case .codeTemplate: return "Apply code template"
        case .designTemplate: return "Apply design template"
        case .addCallouts: return "Add numbered callouts"
        case .improveReadability: return "Improve readability"
        }
    }
    
    var description: String {
        switch self {
        case .cropToFocus: return "AI detected the main focus area"
        case .highlightError: return "Error message found in text"
        case .codeTemplate: return "Code detected, apply syntax highlighting"
        case .designTemplate: return "UI elements detected"
        case .addCallouts: return "Add step-by-step callouts"
        case .improveReadability: return "Enhance contrast and clarity"
        }
    }
}

enum SmartTemplate {
    case codeSnippet
    case errorReport
    case uiMockup
    case tutorial
    case comparison
    
    var name: String {
        switch self {
        case .codeSnippet: return "Code Snippet"
        case .errorReport: return "Error Report"  
        case .uiMockup: return "UI Mockup"
        case .tutorial: return "Tutorial Step"
        case .comparison: return "Before/After"
        }
    }
}

// MARK: - Supporting Views

struct AISuggestionsSection: View {
    @ObservedObject var assistant: AIAssistantManager
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("AI Suggestions", systemImage: "sparkles")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
            
            ForEach(assistant.suggestions, id: \\.self) { suggestion in
                AISuggestionCard(suggestion: suggestion)
            }
        }
    }
}

struct AISuggestionCard: View {
    let suggestion: AISuggestion
    @State private var isHovered = false
    
    var body: some View {
        Button(action: applySuggestion) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: "magic.wand")
                        .foregroundColor(.blue)
                    Text(suggestion.title)
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                }
                
                Text(suggestion.description)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isHovered ? Color.blue.opacity(0.1) : Color.secondary.opacity(0.05))
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
    
    private func applySuggestion() {
        // Apply the AI suggestion
        print("Applying suggestion: \\(suggestion.title)")
    }
}

struct SensitiveDataAlert: View {
    let count: Int
    let onShowDetails: () -> Void
    
    var body: some View {
        Button(action: onShowDetails) {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.orange)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("⚠️ Sensitive Data Detected")
                        .font(.system(size: 11, weight: .semibold))
                    Text("\\(count) item\\(count == 1 ? "" : "s") found")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .foregroundColor(.secondary)
                    .font(.system(size: 10))
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.orange.opacity(0.1))
            )
        }
        .buttonStyle(.plain)
    }
}

struct OCRSection: View {
    let text: String
    @State private var isExpanded = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Extracted Text", systemImage: "doc.text")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Button(action: copyText) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
            }
            
            Text(text.prefix(isExpanded ? text.count : 100))
                .font(.system(size: 10, design: .monospaced))
                .padding(8)
                .background(Color.secondary.opacity(0.05))
                .cornerRadius(6)
                .onTapGesture {
                    isExpanded.toggle()
                }
            
            if text.count > 100 && !isExpanded {
                Text("Tap to expand...")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private func copyText() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

struct EnhancedToolsSection: View {
    @Binding var selectedTool: EditorTool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ENHANCED TOOLS")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
            
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 50))], spacing: 8) {
                EnhancedToolButton(icon: "arrow.up.right", tool: .arrow, selected: $selectedTool, tooltip: "Smart Arrow")
                EnhancedToolButton(icon: "rectangle.dashed", tool: .rectangle, selected: $selectedTool, tooltip: "Rectangle")
                EnhancedToolButton(icon: "circle", tool: .circle, selected: $selectedTool, tooltip: "Circle")
                EnhancedToolButton(icon: "textformat", tool: .text, selected: $selectedTool, tooltip: "Text with Auto-formatting")
                EnhancedToolButton(icon: "scribble.variable", tool: .draw, selected: $selectedTool, tooltip: "Freehand Drawing")
                EnhancedToolButton(icon: "eye.slash.fill", tool: .blur, selected: $selectedTool, tooltip: "Smart Blur")
                EnhancedToolButton(icon: "number.square", tool: .number, selected: $selectedTool, tooltip: "Numbered Steps")
                EnhancedToolButton(icon: "magnifyingglass", tool: .magnify, selected: $selectedTool, tooltip: "Magnify")
            }
        }
    }
}

struct EnhancedToolButton: View {
    let icon: String
    let tool: EditorTool
    @Binding var selected: EditorTool
    let tooltip: String
    
    @State private var isHovered = false
    
    var body: some View {
        Button(action: { selected = tool }) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .frame(width: 44, height: 32)
                
                if isHovered || selected == tool {
                    Text(tool.shortName)
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.secondary)
                        .transition(.opacity)
                }
            }
            .frame(width: 50, height: selected == tool ? 50 : 44)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(selected == tool ? Color.accentColor : (isHovered ? Color.secondary.opacity(0.2) : Color.clear))
            )
            .foregroundColor(selected == tool ? .white : .primary)
            .scaleEffect(isHovered ? 1.05 : 1.0)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .help(tooltip)
    }
}

// MARK: - Extended EditorTool

extension EditorTool {
    case magnify
    
    var shortName: String {
        switch self {
        case .none: return ""
        case .arrow: return "Arrow"
        case .rectangle: return "Rect"
        case .circle: return "Circle"  
        case .text: return "Text"
        case .draw: return "Draw"
        case .blur: return "Blur"
        case .number: return "Steps"
        case .magnify: return "Zoom"
        }
    }
}

// Additional supporting views would continue here...