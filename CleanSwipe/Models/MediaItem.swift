import Foundation
import Photos
import SwiftUI

struct MediaItem: Identifiable, Hashable {
    let id: String // localIdentifier dari PHAsset
    let asset: PHAsset
    let size: Int64
    let creationDate: Date?
    let duration: TimeInterval
    let isWhatsApp: Bool
    let filename: String
    
    // Hash untuk duplicate detection
    var contentHash: String?
    
    init(asset: PHAsset, size: Int64 = 0, isWhatsApp: Bool = false, filename: String = "") {
        self.id = asset.localIdentifier
        self.asset = asset
        self.size = size
        self.creationDate = asset.creationDate
        self.duration = asset.duration
        self.isWhatsApp = isWhatsApp
        self.filename = filename
    }
    
    var sizeString: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }
    
    var formattedDate: String {
        guard let date = creationDate else { return "Unknown Date" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    var isVideo: Bool {
        asset.mediaType == .video
    }
    
    var isScreenshot: Bool {
        asset.mediaSubtypes.contains(.photoScreenshot)
    }
}
