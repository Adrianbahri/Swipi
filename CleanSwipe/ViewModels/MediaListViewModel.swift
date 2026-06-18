import Foundation
import Combine
import SwiftUI

enum MediaFilter {
    case largestFiles
    case screenshots
    case largeVideos
    case whatsapp
}

class MediaListViewModel: ObservableObject {
    @Published var items: [MediaItem] = []
    @Published var selectedItems: Set<MediaItem> = []
    @Published var isLoading = true
    
    let filterType: MediaFilter
    
    init(filterType: MediaFilter, allMedia: [MediaItem]) {
        self.filterType = filterType
        self.loadItems(from: allMedia)
    }
    
    private func loadItems(from allMedia: [MediaItem]) {
        // Set loading state immediately to render the skeleton screen
        self.isLoading = true
        
        // Delay the start of sorting/filtering slightly (0.35s) to allow
        // the push navigation transition to complete smoothly at 120 FPS.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            DispatchQueue.global(qos: .userInitiated).async {
                var filtered: [MediaItem] = []
                
                switch self.filterType {
                case .largestFiles:
                    filtered = allMedia.sorted(by: { $0.size > $1.size })
                case .screenshots:
                    filtered = allMedia.filter { $0.isScreenshot }
                case .largeVideos:
                    filtered = allMedia.filter { $0.isVideo }
                        .sorted(by: { $0.size > $1.size })
                case .whatsapp:
                    filtered = allMedia.filter { $0.isWhatsApp }
                        .sorted(by: { $0.creationDate ?? Date() > $1.creationDate ?? Date() })
                }
                
                DispatchQueue.main.async {
                    // Animate the transition from SkeletonCell to loaded cells
                    withAnimation(.easeInOut(duration: 0.3)) {
                        self.items = filtered
                        self.isLoading = false
                    }
                }
            }
        }
    }
    
    func toggleSelection(for item: MediaItem) {
        if selectedItems.contains(item) {
            selectedItems.remove(item)
        } else {
            selectedItems.insert(item)
        }
    }
    
    func selectAll() {
        selectedItems = Set(items)
    }
    
    func deselectAll() {
        selectedItems.removeAll()
    }
}
