import AppKit
import SwiftUI
import CoreGraphics
import Vision

enum CaptureMode {
    case snap    // Quick: preview 0.5s → clipboard
    case pause   // Edit: opens editor
}

enum CaptureType {
    case area
    case fullscreen
    case window
}

struct CaptureResult {
    let image: NSImage
    let timestamp: Date
    let type: CaptureType
    let bounds: CGRect
    let ocrText: String?
    let sensitiveData: [SensitiveRegion]?
}

struct SensitiveRegion {
    let rect: CGRect
    let type: SensitiveDataType
    let confidence: Float
}

enum SensitiveDataType {
    case email
    case phone
    case creditCard
    case ssn
    case password
    case apiKey
    case custom(String)
}

@MainActor
class ScreenshotManagerV2: ObservableObject {
    @Published var lastCapture: CaptureResult?
    @Published var isCapturing = false
    @Published var captureProgress: Float = 0.0
    
    private var historyManager: HistoryManager
    private var ocrManager: OCRManager
    private var privacyManager: PrivacyManager
    private var previewWindow: PreviewWindow?
    
    init(historyManager: HistoryManager) {
        self.historyManager = historyManager
        self.ocrManager = OCRManager()
        self.privacyManager = PrivacyManager()
    }
    
    // MARK: - Enhanced Capture Methods
    
    func captureArea(mode: CaptureMode) async {
        await performCapture(type: .area, mode: mode)
    }
    
    func captureFullScreen(mode: CaptureMode) async {
        await performCapture(type: .fullscreen, mode: mode)
    }
    
    func captureWindow(mode: CaptureMode) async {
        await performCapture(type: .window, mode: mode)
    }
    
    private func performCapture(type: CaptureType, mode: CaptureMode) async {
        isCapturing = true
        captureProgress = 0.0
        
        do {
            // Phase 1: Capture (20%)
            let (image, bounds) = try await captureImage(type: type)
            captureProgress = 0.2
            
            // Phase 2: OCR Processing (40%)
            let ocrText = await ocrManager.extractText(from: image)
            captureProgress = 0.6
            
            // Phase 3: Privacy Detection (20%)
            let sensitiveData = await privacyManager.detectSensitiveData(in: ocrText, image: image)
            captureProgress = 0.8
            
            // Phase 4: Processing Complete (20%)
            let result = CaptureResult(
                image: image,
                timestamp: Date(),
                type: type,
                bounds: bounds,
                ocrText: ocrText,
                sensitiveData: sensitiveData
            )
            
            lastCapture = result
            captureProgress = 1.0
            
            // Save to history
            let savedPath = historyManager.saveCapture(image: image)
            
            switch mode {
            case .snap:
                copyToClipboard(image: image)
                await showEnhancedPreview(result: result, path: savedPath)
            case .pause:
                await openEnhancedEditor(result: result, path: savedPath)
            }
            
        } catch {
            print("Capture failed: \\(error)")
        }
        
        isCapturing = false
        captureProgress = 0.0
    }
    
    private func captureImage(type: CaptureType) async throws -> (NSImage, CGRect) {
        switch type {
        case .fullscreen:
            return try await captureFullScreenNative()
        case .area:
            return try await captureAreaWithSelection()
        case .window:
            return try await captureWindowWithPicker()
        }
    }
    
    // MARK: - Native Capture Implementation
    
    private func captureFullScreenNative() async throws -> (NSImage, CGRect) {
        guard let mainDisplay = CGMainDisplayID() != 0 ? CGMainDisplayID() : nil else {
            throw CaptureError.noDisplay
        }
        
        guard let cgImage = CGDisplayCreateImage(mainDisplay) else {
            throw CaptureError.captureFailure
        }
        
        let nsImage = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
        let bounds = CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height)
        
        return (nsImage, bounds)
    }
    
    private func captureAreaWithSelection() async throws -> (NSImage, CGRect) {
        // For now, fallback to screencapture but with better integration
        return try await withCheckedThrowingContinuation { continuation in
            let tempPath = NSTemporaryDirectory() + "robshot_\\(Date().timeIntervalSince1970).png"
            
            let task = Process()
            task.launchPath = "/usr/sbin/screencapture"
            task.arguments = ["-i", "-s", tempPath]
            
            task.terminationHandler = { process in
                if process.terminationStatus == 0,
                   let image = NSImage(contentsOfFile: tempPath) {
                    let bounds = CGRect(origin: .zero, size: image.size)
                    
                    // Clean up temp file
                    try? FileManager.default.removeItem(atPath: tempPath)
                    
                    continuation.resume(returning: (image, bounds))
                } else {
                    continuation.resume(throwing: CaptureError.captureFailure)
                }
            }
            
            try? task.run()
        }
    }
    
    private func captureWindowWithPicker() async throws -> (NSImage, CGRect) {
        // Implementation similar to captureAreaWithSelection but with -i -w flags
        return try await withCheckedThrowingContinuation { continuation in
            let tempPath = NSTemporaryDirectory() + "robshot_\\(Date().timeIntervalSince1970).png"
            
            let task = Process()
            task.launchPath = "/usr/sbin/screencapture"
            task.arguments = ["-i", "-w", tempPath]
            
            task.terminationHandler = { process in
                if process.terminationStatus == 0,
                   let image = NSImage(contentsOfFile: tempPath) {
                    let bounds = CGRect(origin: .zero, size: image.size)
                    
                    try? FileManager.default.removeItem(atPath: tempPath)
                    continuation.resume(returning: (image, bounds))
                } else {
                    continuation.resume(throwing: CaptureError.captureFailure)
                }
            }
            
            try? task.run()
        }
    }
    
    // MARK: - Clipboard & UI
    
    func copyToClipboard(image: NSImage) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([image])
    }
    
    private func showEnhancedPreview(result: CaptureResult, path: String?) async {
        previewWindow = EnhancedPreviewWindow(result: result, path: path, manager: self)
        previewWindow?.show()
        previewWindow?.startDismissTimer(seconds: 4.0)
    }
    
    private func openEnhancedEditor(result: CaptureResult, path: String?) async {
        let editorWindow = EnhancedEditorWindow(result: result, path: path, manager: self)
        editorWindow.show()
    }
}

// MARK: - OCR Manager

@MainActor
class OCRManager: ObservableObject {
    
    func extractText(from image: NSImage) async -> String? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: nil)
                    return
                }
                
                let extractedText = observations.compactMap { observation in
                    observation.topCandidates(1).first?.string
                }.joined(separator: "\\n")
                
                continuation.resume(returning: extractedText.isEmpty ? nil : extractedText)
            }
            
            // Configure for better accuracy
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["en-US", "pt-BR"]
            request.usesLanguageCorrection = true
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}

// MARK: - Privacy Manager

@MainActor
class PrivacyManager: ObservableObject {
    
    private let sensitivePatterns: [SensitiveDataType: NSRegularExpression] = {
        var patterns: [SensitiveDataType: NSRegularExpression] = [:]
        
        // Email pattern
        if let emailRegex = try? NSRegularExpression(
            pattern: "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}",
            options: .caseInsensitive
        ) {
            patterns[.email] = emailRegex
        }
        
        // Phone pattern (US/BR formats)
        if let phoneRegex = try? NSRegularExpression(
            pattern: "(\\(\\d{2}\\)\\s?\\d{4,5}[-.]?\\d{4}|\\d{3}[-.]?\\d{3}[-.]?\\d{4})",
            options: []
        ) {
            patterns[.phone] = phoneRegex
        }
        
        // Credit Card pattern
        if let cardRegex = try? NSRegularExpression(
            pattern: "\\b\\d{4}[-\\s]?\\d{4}[-\\s]?\\d{4}[-\\s]?\\d{4}\\b",
            options: []
        ) {
            patterns[.creditCard] = cardRegex
        }
        
        // SSN/CPF pattern
        if let ssnRegex = try? NSRegularExpression(
            pattern: "\\b\\d{3}[-.]?\\d{2}[-.]?\\d{4}\\b|\\d{3}\\.\\d{3}\\.\\d{3}[-.]?\\d{2}\\b",
            options: []
        ) {
            patterns[.ssn] = ssnRegex
        }
        
        // API Key pattern
        if let apiKeyRegex = try? NSRegularExpression(
            pattern: "\\b[a-zA-Z0-9]{32,}\\b|\\bsk-[a-zA-Z0-9]{48,}\\b",
            options: []
        ) {
            patterns[.apiKey] = apiKeyRegex
        }
        
        return patterns
    }()
    
    func detectSensitiveData(in text: String?, image: NSImage) async -> [SensitiveRegion]? {
        guard let text = text, !text.isEmpty else { return nil }
        
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var regions: [SensitiveRegion] = []
                
                for (type, pattern) in self.sensitivePatterns {
                    let matches = pattern.matches(in: text, range: NSRange(text.startIndex..., in: text))
                    
                    for match in matches {
                        // For now, we'll create placeholder regions
                        // In a full implementation, we'd map text positions back to image coordinates
                        let region = SensitiveRegion(
                            rect: CGRect(x: 0, y: 0, width: 100, height: 20),
                            type: type,
                            confidence: 0.8
                        )
                        regions.append(region)
                    }
                }
                
                continuation.resume(returning: regions.isEmpty ? nil : regions)
            }
        }
    }
}

// MARK: - Error Types

enum CaptureError: Error {
    case noDisplay
    case captureFailure
    case permissionDenied
    case unknown
}

// MARK: - Enhanced Windows (Placeholder implementations)

class EnhancedPreviewWindow: PreviewWindow {
    // Enhanced version with OCR preview, sensitive data warnings, etc.
    // Implementation would extend the current PreviewWindow
}

class EnhancedEditorWindow: EditorWindow {
    // Enhanced version with smart suggestions, AI assistance, etc.
    // Implementation would extend the current EditorWindow
}