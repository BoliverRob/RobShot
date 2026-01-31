import AppKit
import Foundation

struct CaptureItem: Identifiable, Codable {
    let id: UUID
    let filename: String
    let date: Date
    let width: Int
    let height: Int
    
    var path: String {
        HistoryManager.capturesDirectory.appendingPathComponent(filename).path
    }
    
    var thumbnail: NSImage? {
        NSImage(contentsOfFile: path)
    }
}

class HistoryManager: ObservableObject {
    @Published var captures: [CaptureItem] = []
    
    static var capturesDirectory: URL {
        let pictures = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first!
        let robshot = pictures.appendingPathComponent("RobShot")
        
        // Create directory if needed
        if !FileManager.default.fileExists(atPath: robshot.path) {
            try? FileManager.default.createDirectory(at: robshot, withIntermediateDirectories: true)
        }
        
        // Create date subfolder
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let dateFolder = robshot.appendingPathComponent(dateFormatter.string(from: Date()))
        
        if !FileManager.default.fileExists(atPath: dateFolder.path) {
            try? FileManager.default.createDirectory(at: dateFolder, withIntermediateDirectories: true)
        }
        
        return dateFolder
    }
    
    init() {
        loadHistory()
    }
    
    func saveCapture(image: NSImage) -> String? {
        let timestamp = Int(Date().timeIntervalSince1970 * 1000)
        let filename = "RobShot_\(timestamp).png"
        let url = Self.capturesDirectory.appendingPathComponent(filename)
        
        guard let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            return nil
        }
        
        do {
            try pngData.write(to: url)
            
            let item = CaptureItem(
                id: UUID(),
                filename: filename,
                date: Date(),
                width: Int(image.size.width),
                height: Int(image.size.height)
            )
            
            DispatchQueue.main.async {
                self.captures.insert(item, at: 0)
                // Keep only last 50
                if self.captures.count > 50 {
                    self.captures = Array(self.captures.prefix(50))
                }
            }
            
            return url.path
        } catch {
            print("Failed to save: \(error)")
            return nil
        }
    }
    
    private func loadHistory() {
        // Load recent captures from directory
        let picturesDir = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first!
        let robshotDir = picturesDir.appendingPathComponent("RobShot")
        
        guard FileManager.default.fileExists(atPath: robshotDir.path) else { return }
        
        var items: [CaptureItem] = []
        
        if let dateFolders = try? FileManager.default.contentsOfDirectory(atPath: robshotDir.path) {
            for dateFolder in dateFolders.sorted().reversed().prefix(7) {
                let folderPath = robshotDir.appendingPathComponent(dateFolder)
                if let files = try? FileManager.default.contentsOfDirectory(atPath: folderPath.path) {
                    for file in files.filter({ $0.hasSuffix(".png") }).sorted().reversed() {
                        let filePath = folderPath.appendingPathComponent(file)
                        if let image = NSImage(contentsOfFile: filePath.path) {
                            let attrs = try? FileManager.default.attributesOfItem(atPath: filePath.path)
                            let date = attrs?[.creationDate] as? Date ?? Date()
                            
                            items.append(CaptureItem(
                                id: UUID(),
                                filename: file,
                                date: date,
                                width: Int(image.size.width),
                                height: Int(image.size.height)
                            ))
                        }
                    }
                }
            }
        }
        
        self.captures = Array(items.prefix(50))
    }
    
    func deleteCapture(_ item: CaptureItem) {
        try? FileManager.default.removeItem(atPath: item.path)
        captures.removeAll { $0.id == item.id }
    }
    
    func openInFinder(_ item: CaptureItem) {
        NSWorkspace.shared.selectFile(item.path, inFileViewerRootedAtPath: "")
    }
    
    func openCapturesFolder() {
        NSWorkspace.shared.open(Self.capturesDirectory)
    }
}
