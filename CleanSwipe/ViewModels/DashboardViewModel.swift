import Foundation
import Combine

class DashboardViewModel: ObservableObject {
    @Published var totalPhotos: Int = 0
    @Published var totalVideos: Int = 0
    @Published var totalScreenshots: Int = 0
    @Published var totalWhatsApp: Int = 0
    
    @Published var totalSize: Int64 = 0
    @Published var potentialCleanupSize: Int64 = 0
    
    @Published var isLoading: Bool = true
    @Published var isLoadingSizes: Bool = false
    
    var allMedia: [MediaItem] = []
    private var hasAnalyzed = false
    
    func analyzeGallery(force: Bool = false) {
        if !force && hasAnalyzed { return }
        self.isLoading = true
        
        PhotoManager.shared.fetchAllMedia(
            onInitialLoad: { [weak self] items in
                guard let self = self else { return }
                self.allMedia = items
                
                // Resolve queued items from saved identifiers
                DeleteQueueManager.shared.resolveQueue(with: items)
                
                self.recalculateStats()
                self.isLoading = false
                self.isLoadingSizes = true
            },
            onSizesUpdated: { [weak self] updatedSizes in
                guard let self = self else { return }
                
                // Update sizes of matching media items
                for i in 0..<self.allMedia.count {
                    let id = self.allMedia[i].id
                    if let size = updatedSizes[id] {
                        let oldItem = self.allMedia[i]
                        self.allMedia[i] = MediaItem(
                            asset: oldItem.asset,
                            size: size,
                            isWhatsApp: oldItem.isWhatsApp,
                            filename: oldItem.filename
                        )
                    }
                }
                
                // Recalculate stats with the newly fetched sizes
                self.recalculateStats()
            },
            onComplete: { [weak self] in
                guard let self = self else { return }
                self.isLoadingSizes = false
                self.hasAnalyzed = true
            }
        )
    }
    
    private func recalculateStats() {
        var photos = 0
        var videos = 0
        var screenshots = 0
        var whatsapp = 0
        var size: Int64 = 0
        
        for item in allMedia {
            size += item.size
            if item.isVideo {
                videos += 1
            } else if item.isScreenshot {
                screenshots += 1
            } else {
                photos += 1
            }
            
            if item.isWhatsApp {
                whatsapp += 1
            }
        }
        
        self.totalPhotos = photos
        self.totalVideos = videos
        self.totalScreenshots = screenshots
        self.totalWhatsApp = whatsapp
        self.totalSize = size
    }
    
    var totalSizeFormatted: String {
        formatBytes(totalSize)
    }
    
    var potentialCleanupFormatted: String {
        formatBytes(potentialCleanupSize)
    }
    
    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}
