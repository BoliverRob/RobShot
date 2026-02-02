import Foundation
import Vision
import CoreImage
import AppKit
import NaturalLanguage

// MARK: - Enhanced Privacy Protection System

@MainActor
class PrivacyGuardManager: ObservableObject {
    @Published var detectedRegions: [SensitiveRegion] = []
    @Published var isAnalyzing = false
    @Published var privacyScore: PrivacyScore = .safe
    
    private let regexPatterns = PrivacyPatterns()
    private let mlAnalyzer = MLPrivacyAnalyzer()
    
    // MARK: - Main Detection Pipeline
    
    func analyzeImage(_ image: NSImage, withText text: String?) async -> PrivacyAnalysisResult {
        isAnalyzing = true
        defer { isAnalyzing = false }
        
        var regions: [SensitiveRegion] = []
        
        // 1. Text-based detection (if OCR available)
        if let text = text {
            regions.append(contentsOf: await analyzeTextPatterns(text, in: image))
        }
        
        // 2. Visual pattern detection
        regions.append(contentsOf: await analyzeVisualPatterns(image))
        
        // 3. ML-based detection for complex patterns
        regions.append(contentsOf: await mlAnalyzer.detectSensitiveContent(in: image))
        
        // 4. Remove duplicates and merge overlapping regions
        regions = mergeSimilarRegions(regions)
        
        detectedRegions = regions
        privacyScore = calculatePrivacyScore(for: regions)
        
        return PrivacyAnalysisResult(
            regions: regions,
            score: privacyScore,
            recommendations: generateRecommendations(for: regions)
        )
    }
    
    // MARK: - Text Pattern Analysis
    
    private func analyzeTextPatterns(_ text: String, in image: NSImage) async -> [SensitiveRegion] {
        var regions: [SensitiveRegion] = []
        
        // Enhanced regex-based detection
        for (type, pattern) in regexPatterns.allPatterns {
            let matches = pattern.matches(in: text, range: NSRange(text.startIndex..., in: text))
            
            for match in matches {
                if let sensitiveText = String(text[Range(match.range, in: text)!]) {
                    // Try to locate this text in the image
                    if let visualRegion = await locateTextInImage(sensitiveText, in: image) {
                        let region = SensitiveRegion(
                            id: UUID(),
                            rect: visualRegion,
                            type: type,
                            confidence: calculateConfidence(for: type, text: sensitiveText),
                            detectedText: sensitiveText,
                            recommendedAction: .autoBlur
                        )
                        regions.append(region)
                    }
                }
            }
        }
        
        // Natural Language processing for context
        regions.append(contentsOf: await analyzeTextContext(text, in: image))
        
        return regions
    }
    
    // MARK: - Visual Pattern Analysis
    
    private func analyzeVisualPatterns(_ image: NSImage) async -> [SensitiveRegion] {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return []
        }
        
        var regions: [SensitiveRegion] = []
        
        // 1. Credit card detection (visual pattern)
        regions.append(contentsOf: await detectCreditCardVisuals(cgImage))
        
        // 2. QR code detection (often contains sensitive data)
        regions.append(contentsOf: await detectQRCodes(cgImage))
        
        // 3. Face detection (privacy concern)
        regions.append(contentsOf: await detectFaces(cgImage))
        
        // 4. Password field detection (visual cues)
        regions.append(contentsOf: await detectPasswordFields(cgImage))
        
        return regions
    }
    
    // MARK: - Advanced Detection Methods
    
    private func analyzeTextContext(_ text: String, in image: NSImage) async -> [SensitiveRegion] {
        let languageRecognizer = NLLanguageRecognizer()
        languageRecognizer.processString(text)
        
        var regions: [SensitiveRegion] = []
        
        // Detect sensitive context using NL
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        
        let options: NLTagger.Options = [.omitPunctuation, .omitWhitespace, .joinNames]
        let range = text.startIndex..<text.endIndex
        
        tagger.enumerateTags(in: range, unit: .word, scheme: .nameType, options: options) { tag, tokenRange in
            if let tag = tag {
                switch tag {
                case .personalName:
                    if let region = await self.locateTextInImage(String(text[tokenRange]), in: image) {
                        regions.append(SensitiveRegion(
                            id: UUID(),
                            rect: region,
                            type: .personalName,
                            confidence: 0.8,
                            detectedText: String(text[tokenRange]),
                            recommendedAction: .review
                        ))
                    }
                case .placeName:
                    // Location data might be sensitive
                    if let region = await self.locateTextInImage(String(text[tokenRange]), in: image) {
                        regions.append(SensitiveRegion(
                            id: UUID(),
                            rect: region,
                            type: .locationData,
                            confidence: 0.6,
                            detectedText: String(text[tokenRange]),
                            recommendedAction: .review
                        ))
                    }
                case .organizationName:
                    // Company names might be confidential
                    if let region = await self.locateTextInImage(String(text[tokenRange]), in: image) {
                        regions.append(SensitiveRegion(
                            id: UUID(),
                            rect: region,
                            type: .companyInfo,
                            confidence: 0.5,
                            detectedText: String(text[tokenRange]),
                            recommendedAction: .review
                        ))
                    }
                default:
                    break
                }
            }
            return true
        }
        
        return regions
    }
    
    private func detectCreditCardVisuals(_ cgImage: CGImage) async -> [SensitiveRegion] {
        // Use Vision framework to detect rectangular shapes that might be cards
        return await withCheckedContinuation { continuation in
            let request = VNDetectRectanglesRequest { request, error in
                guard let observations = request.results as? [VNRectangleObservation] else {
                    continuation.resume(returning: [])
                    return
                }
                
                let regions = observations.compactMap { observation -> SensitiveRegion? in
                    // Check if rectangle has card-like proportions
                    let aspectRatio = observation.boundingBox.width / observation.boundingBox.height
                    let cardAspectRatio: Float = 1.586 // Standard credit card ratio
                    
                    if abs(aspectRatio - cardAspectRatio) < 0.2 {
                        let rect = self.visionToImageRect(observation.boundingBox, imageSize: CGSize(width: cgImage.width, height: cgImage.height))
                        return SensitiveRegion(
                            id: UUID(),
                            rect: rect,
                            type: .creditCard,
                            confidence: 0.7,
                            detectedText: nil,
                            recommendedAction: .autoBlur
                        )
                    }
                    return nil
                }
                
                continuation.resume(returning: regions)
            }
            
            request.minimumAspectRatio = 1.3
            request.maximumAspectRatio = 1.8
            request.minimumSize = 0.1
            request.maximumObservations = 10
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }
    
    private func detectQRCodes(_ cgImage: CGImage) async -> [SensitiveRegion] {
        return await withCheckedContinuation { continuation in
            let request = VNDetectBarcodesRequest { request, error in
                guard let observations = request.results as? [VNBarcodeObservation] else {
                    continuation.resume(returning: [])
                    return
                }
                
                let regions = observations.map { observation in
                    let rect = self.visionToImageRect(observation.boundingBox, imageSize: CGSize(width: cgImage.width, height: cgImage.height))
                    return SensitiveRegion(
                        id: UUID(),
                        rect: rect,
                        type: .qrCode,
                        confidence: 0.9,
                        detectedText: observation.payloadStringValue,
                        recommendedAction: .review
                    )
                }
                
                continuation.resume(returning: regions)
            }
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }
    
    private func detectFaces(_ cgImage: CGImage) async -> [SensitiveRegion] {
        return await withCheckedContinuation { continuation in
            let request = VNDetectFaceRectanglesRequest { request, error in
                guard let observations = request.results as? [VNFaceObservation] else {
                    continuation.resume(returning: [])
                    return
                }
                
                let regions = observations.map { observation in
                    let rect = self.visionToImageRect(observation.boundingBox, imageSize: CGSize(width: cgImage.width, height: cgImage.height))
                    return SensitiveRegion(
                        id: UUID(),
                        rect: rect,
                        type: .faceData,
                        confidence: Float(observation.confidence),
                        detectedText: nil,
                        recommendedAction: .autoBlur
                    )
                }
                
                continuation.resume(returning: regions)
            }
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }
    
    private func detectPasswordFields(_ cgImage: CGImage) async -> [SensitiveRegion] {
        // Detect text fields with dots/asterisks (password indicators)
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: [])
                    return
                }
                
                var regions: [SensitiveRegion] = []
                
                for observation in observations {
                    if let topCandidate = observation.topCandidates(1).first {
                        let text = topCandidate.string
                        
                        // Check for password patterns (dots, asterisks)
                        if self.isPasswordPattern(text) {
                            let rect = self.visionToImageRect(observation.boundingBox, imageSize: CGSize(width: cgImage.width, height: cgImage.height))
                            regions.append(SensitiveRegion(
                                id: UUID(),
                                rect: rect,
                                type: .password,
                                confidence: 0.8,
                                detectedText: text,
                                recommendedAction: .autoBlur
                            ))
                        }
                    }
                }
                
                continuation.resume(returning: regions)
            }
            
            request.recognitionLevel = .fast
            request.usesLanguageCorrection = false
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }
    
    // MARK: - Text Location in Image
    
    private func locateTextInImage(_ text: String, in image: NSImage) async -> CGRect? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: nil)
                    return
                }
                
                for observation in observations {
                    for candidate in observation.topCandidates(3) {
                        if candidate.string.contains(text) || text.contains(candidate.string) {
                            let rect = self.visionToImageRect(observation.boundingBox, imageSize: image.size)
                            continuation.resume(returning: rect)
                            return
                        }
                    }
                }
                
                continuation.resume(returning: nil)
            }
            
            request.recognitionLevel = .accurate
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }
    
    // MARK: - Utility Functions
    
    private func visionToImageRect(_ visionRect: CGRect, imageSize: CGSize) -> CGRect {
        // Convert from Vision's normalized coordinates to image coordinates
        return CGRect(
            x: visionRect.minX * imageSize.width,
            y: (1 - visionRect.maxY) * imageSize.height, // Vision uses bottom-left origin
            width: visionRect.width * imageSize.width,
            height: visionRect.height * imageSize.height
        )
    }
    
    private func isPasswordPattern(_ text: String) -> Bool {
        // Check for common password field patterns
        let dotPattern = text.filter { $0 == "•" }.count
        let asteriskPattern = text.filter { $0 == "*" }.count
        let totalChars = text.count
        
        return (dotPattern > totalChars / 2) || (asteriskPattern > totalChars / 2)
    }
    
    private func calculateConfidence(for type: SensitiveDataType, text: String) -> Float {
        switch type {
        case .email:
            return text.contains("@") && text.contains(".") ? 0.95 : 0.7
        case .phone:
            let numbers = text.filter { $0.isNumber }.count
            return numbers >= 10 ? 0.9 : 0.6
        case .creditCard:
            let numbers = text.filter { $0.isNumber }.count
            return numbers >= 13 ? 0.95 : 0.5
        case .ssn, .cpf:
            return 0.8
        case .apiKey:
            return text.count >= 32 ? 0.9 : 0.6
        case .password:
            return 0.7
        default:
            return 0.5
        }
    }
    
    private func mergeSimilarRegions(_ regions: [SensitiveRegion]) -> [SensitiveRegion] {
        var merged: [SensitiveRegion] = []
        
        for region in regions {
            var shouldMerge = false
            
            for (index, existingRegion) in merged.enumerated() {
                if region.type == existingRegion.type && 
                   region.rect.intersects(existingRegion.rect.insetBy(dx: -10, dy: -10)) {
                    // Merge overlapping regions of same type
                    let unionRect = region.rect.union(existingRegion.rect)
                    let avgConfidence = (region.confidence + existingRegion.confidence) / 2
                    
                    merged[index] = SensitiveRegion(
                        id: existingRegion.id,
                        rect: unionRect,
                        type: region.type,
                        confidence: avgConfidence,
                        detectedText: existingRegion.detectedText ?? region.detectedText,
                        recommendedAction: region.recommendedAction
                    )
                    shouldMerge = true
                    break
                }
            }
            
            if !shouldMerge {
                merged.append(region)
            }
        }
        
        return merged
    }
    
    private func calculatePrivacyScore(for regions: [SensitiveRegion]) -> PrivacyScore {
        let highRiskTypes: Set<SensitiveDataType> = [.creditCard, .ssn, .password, .apiKey]
        let mediumRiskTypes: Set<SensitiveDataType> = [.email, .phone, .personalName]
        
        var riskScore = 0
        
        for region in regions {
            if highRiskTypes.contains(region.type) {
                riskScore += 10
            } else if mediumRiskTypes.contains(region.type) {
                riskScore += 5
            } else {
                riskScore += 2
            }
        }
        
        switch riskScore {
        case 0: return .safe
        case 1...5: return .low
        case 6...15: return .medium
        default: return .high
        }
    }
    
    private func generateRecommendations(for regions: [SensitiveRegion]) -> [PrivacyRecommendation] {
        var recommendations: [PrivacyRecommendation] = []
        
        let autoBlurCount = regions.filter { $0.recommendedAction == .autoBlur }.count
        let reviewCount = regions.filter { $0.recommendedAction == .review }.count
        
        if autoBlurCount > 0 {
            recommendations.append(.autoBlurSuggestion(count: autoBlurCount))
        }
        
        if reviewCount > 0 {
            recommendations.append(.manualReview(count: reviewCount))
        }
        
        if regions.contains(where: { $0.type == .faceData }) {
            recommendations.append(.facePrivacy)
        }
        
        if regions.contains(where: { $0.type == .creditCard || $0.type == .ssn }) {
            recommendations.append(.financialDataWarning)
        }
        
        return recommendations
    }
}

// MARK: - ML Privacy Analyzer

class MLPrivacyAnalyzer {
    func detectSensitiveContent(in image: NSImage) async -> [SensitiveRegion] {
        // Placeholder for future ML model integration
        // This would use Core ML models trained to detect:
        // - Document layouts (forms, contracts)
        // - Sensitive UI elements
        // - Financial documents
        // - Medical records
        // - Legal documents
        
        return []
    }
}

// MARK: - Privacy Patterns

class PrivacyPatterns {
    lazy var allPatterns: [SensitiveDataType: NSRegularExpression] = {
        var patterns: [SensitiveDataType: NSRegularExpression] = [:]
        
        // Enhanced email pattern
        if let emailRegex = try? NSRegularExpression(
            pattern: #"\b[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*\b"#,
            options: [.caseInsensitive]
        ) {
            patterns[.email] = emailRegex
        }
        
        // Enhanced phone patterns (international)
        if let phoneRegex = try? NSRegularExpression(
            pattern: #"(?:\+?1[-.\s]?)?\(?\d{3}\)?[-.\s]?\d{3}[-.\s]?\d{4}|\+\d{1,3}[-.\s]?\d{1,14}|\(\d{2}\)\s?\d{4,5}[-.]?\d{4}"#,
            options: []
        ) {
            patterns[.phone] = phoneRegex
        }
        
        // Enhanced credit card pattern
        if let cardRegex = try? NSRegularExpression(
            pattern: #"\b(?:\d{4}[-\s]?){3}\d{4}\b|\b\d{13,19}\b"#,
            options: []
        ) {
            patterns[.creditCard] = cardRegex
        }
        
        // SSN (US) and CPF (Brazil)
        if let ssnRegex = try? NSRegularExpression(
            pattern: #"\b\d{3}-?\d{2}-?\d{4}\b|\b\d{3}\.?\d{3}\.?\d{3}-?\d{2}\b"#,
            options: []
        ) {
            patterns[.ssn] = ssnRegex
        }
        
        // API Keys and tokens
        if let apiKeyRegex = try? NSRegularExpression(
            pattern: #"\b(?:[a-zA-Z0-9]{32,}|sk-[a-zA-Z0-9]{48,}|pk_[a-zA-Z0-9]{24,}|Bearer\s+[a-zA-Z0-9._-]+)\b"#,
            options: []
        ) {
            patterns[.apiKey] = apiKeyRegex
        }
        
        // IP Addresses
        if let ipRegex = try? NSRegularExpression(
            pattern: #"\b(?:\d{1,3}\.){3}\d{1,3}\b"#,
            options: []
        ) {
            patterns[.ipAddress] = ipRegex
        }
        
        // URLs with potential sensitive parameters
        if let urlRegex = try? NSRegularExpression(
            pattern: #"\bhttps?://[^\s]+(?:token|key|password|secret|auth)=[^\s&]+"#,
            options: [.caseInsensitive]
        ) {
            patterns[.sensitiveUrl] = urlRegex
        }
        
        return patterns
    }()
}

// MARK: - Enhanced Models

struct SensitiveRegion: Identifiable, Equatable {
    let id: UUID
    let rect: CGRect
    let type: SensitiveDataType
    let confidence: Float
    let detectedText: String?
    let recommendedAction: PrivacyAction
    
    static func == (lhs: SensitiveRegion, rhs: SensitiveRegion) -> Bool {
        lhs.id == rhs.id
    }
}

enum SensitiveDataType: CaseIterable {
    case email
    case phone
    case creditCard
    case ssn
    case cpf
    case password
    case apiKey
    case personalName
    case locationData
    case companyInfo
    case faceData
    case qrCode
    case ipAddress
    case sensitiveUrl
    case financialData
    case medicalData
    case legalDocument
    
    var displayName: String {
        switch self {
        case .email: return "Email Address"
        case .phone: return "Phone Number"
        case .creditCard: return "Credit Card"
        case .ssn: return "SSN/Tax ID"
        case .cpf: return "CPF"
        case .password: return "Password"
        case .apiKey: return "API Key/Token"
        case .personalName: return "Personal Name"
        case .locationData: return "Location Data"
        case .companyInfo: return "Company Information"
        case .faceData: return "Face/Person"
        case .qrCode: return "QR Code"
        case .ipAddress: return "IP Address"
        case .sensitiveUrl: return "Sensitive URL"
        case .financialData: return "Financial Information"
        case .medicalData: return "Medical Record"
        case .legalDocument: return "Legal Document"
        }
    }
    
    var icon: String {
        switch self {
        case .email: return "envelope.fill"
        case .phone: return "phone.fill"
        case .creditCard: return "creditcard.fill"
        case .ssn, .cpf: return "doc.text.fill"
        case .password: return "lock.fill"
        case .apiKey: return "key.fill"
        case .personalName: return "person.fill"
        case .locationData: return "location.fill"
        case .companyInfo: return "building.fill"
        case .faceData: return "face.smiling.fill"
        case .qrCode: return "qrcode"
        case .ipAddress: return "network"
        case .sensitiveUrl: return "link"
        case .financialData: return "dollarsign.circle.fill"
        case .medicalData: return "cross.fill"
        case .legalDocument: return "doc.badge.fill"
        }
    }
    
    var riskLevel: PrivacyRiskLevel {
        switch self {
        case .creditCard, .ssn, .cpf, .password, .apiKey, .financialData, .medicalData:
            return .high
        case .email, .phone, .personalName, .faceData, .legalDocument:
            return .medium
        case .locationData, .companyInfo, .qrCode, .ipAddress, .sensitiveUrl:
            return .low
        }
    }
}

enum PrivacyAction {
    case autoBlur
    case review
    case ignore
    case customBlur(intensity: Float)
}

enum PrivacyScore {
    case safe
    case low
    case medium
    case high
    
    var color: NSColor {
        switch self {
        case .safe: return .systemGreen
        case .low: return .systemYellow
        case .medium: return .systemOrange
        case .high: return .systemRed
        }
    }
    
    var description: String {
        switch self {
        case .safe: return "No sensitive data detected"
        case .low: return "Low privacy risk"
        case .medium: return "Medium privacy risk"
        case .high: return "High privacy risk - review required"
        }
    }
}

enum PrivacyRiskLevel {
    case low, medium, high
}

enum PrivacyRecommendation {
    case autoBlurSuggestion(count: Int)
    case manualReview(count: Int)
    case facePrivacy
    case financialDataWarning
    
    var title: String {
        switch self {
        case .autoBlurSuggestion(let count):
            return "Auto-blur \(count) item\(count == 1 ? "" : "s")"
        case .manualReview(let count):
            return "Review \(count) item\(count == 1 ? "" : "s")"
        case .facePrivacy:
            return "Consider face privacy"
        case .financialDataWarning:
            return "Financial data detected"
        }
    }
    
    var description: String {
        switch self {
        case .autoBlurSuggestion:
            return "Automatically blur detected sensitive data"
        case .manualReview:
            return "Manually review flagged content"
        case .facePrivacy:
            return "Faces detected - consider blurring for privacy"
        case .financialDataWarning:
            return "Financial information requires extra care"
        }
    }
}

struct PrivacyAnalysisResult {
    let regions: [SensitiveRegion]
    let score: PrivacyScore
    let recommendations: [PrivacyRecommendation]
}