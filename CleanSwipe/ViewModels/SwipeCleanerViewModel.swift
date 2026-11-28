import Foundation
import Combine
import Photos

class SwipeCleanerViewModel: ObservableObject {
    @Published var queue: [MediaItem] = []
    @Published var itemsToDelete: [MediaItem] = []
    @Published var itemsToKeep: [MediaItem] = []
    
    // Filter State
    private var allMedia: [MediaItem] = []
    @Published var availableYears: [Int] = []
    @Published var availableAlbums: [String] = []
    @Published var selectedYear: Int? = nil
    @Published var selectedAlbum: String? = nil
    private var albumMappings: [String: Set<String>] = [:]
    
    enum ActionType {
        case delete(MediaItem)
        case keep(MediaItem)
    }
    private var actionHistory: [ActionType] = []
    
    var canUndo: Bool { !actionHistory.isEmpty }

    func commitDecisions() {
        let manager = DeleteQueueManager.shared
        manager.enqueue(itemsToDelete)
        manager.enqueueKept(itemsToKeep.map(\.id))
        itemsToDelete.removeAll()
        itemsToKeep.removeAll()
        actionHistory.removeAll()
    }

    func loadMedia(from allMedia: [MediaItem]) {
        self.allMedia = allMedia
        
        // Extract years
        let years = allMedia.compactMap { $0.creationDate }.map { Calendar.current.component(.year, from: $0) }
        self.availableYears = Array(Set(years)).sorted(by: >)
        
        self.fetchAlbums()
        self.applyFilters()
    }
    
    func resetState(with allMedia: [MediaItem]) {
        self.itemsToDelete.removeAll()
        self.itemsToKeep.removeAll()
        self.actionHistory.removeAll()
        DeleteQueueManager.shared.resetSwipeState()
        self.loadMedia(from: allMedia)
    }
    
    private func fetchAlbums() {
        DispatchQueue.global(qos: .userInitiated).async {
            var mappings: [String: Set<String>] = [:]
            let fetchOptions = PHFetchOptions()
            
            // Smart Albums
            let smartAlbums = PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: .any, options: fetchOptions)
            smartAlbums.enumerateObjects { (album, _, _) in
                if let title = album.localizedTitle {
                    let assets = PHAsset.fetchAssets(in: album, options: fetchOptions)
                    var ids = Set<String>()
                    assets.enumerateObjects { (asset, _, _) in
                        ids.insert(asset.localIdentifier)
                    }
                    if !ids.isEmpty { mappings[title] = ids }
                }
            }
            
            // User Albums
            let userAlbums = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: fetchOptions)
            userAlbums.enumerateObjects { (album, _, _) in
                if let title = album.localizedTitle {
                    let assets = PHAsset.fetchAssets(in: album, options: fetchOptions)
                    var ids = Set<String>()
                    assets.enumerateObjects { (asset, _, _) in
                        ids.insert(asset.localIdentifier)
                    }
                    if !ids.isEmpty { mappings[title] = ids }
                }
            }
            
            DispatchQueue.main.async {
                self.albumMappings = mappings
                self.availableAlbums = Array(mappings.keys).sorted()
            }
        }
    }
    
    func applyFilters() {
        var filtered = self.allMedia
        
        if let year = selectedYear {
            filtered = filtered.filter { item in
                guard let date = item.creationDate else { return false }
                return Calendar.current.component(.year, from: date) == year
            }
        }
        
        if let albumName = selectedAlbum, let ids = albumMappings[albumName] {
            filtered = filtered.filter { item in
                return ids.contains(item.id)
            }
        }
        
        // Exclude processed (both local and global)
        let localProcessedIds = Set(itemsToDelete.map(\.id) + itemsToKeep.map(\.id))
        let globalProcessedIds = Set(DeleteQueueManager.shared.queuedItems.map(\.id) + DeleteQueueManager.shared.keptItemIDs)
        let allProcessedIds = localProcessedIds.union(globalProcessedIds)
        
        filtered = filtered.filter { !allProcessedIds.contains($0.id) }
        
        self.queue = Array(filtered.prefix(500))
    }
    
    func swipeRight(on item: MediaItem) {
        if let index = queue.firstIndex(of: item) {
            queue.remove(at: index)
            itemsToDelete.append(item)
            actionHistory.append(.delete(item))
            if queue.isEmpty { applyFilters() }
        }
    }
    
    func swipeLeft(on item: MediaItem) {
        if let index = queue.firstIndex(of: item) {
            queue.remove(at: index)
            itemsToKeep.append(item)
            actionHistory.append(.keep(item))
            if queue.isEmpty { applyFilters() }
        }
    }
    
    func undoLastAction() {
        guard let lastAction = actionHistory.popLast() else { return }
        switch lastAction {
        case .delete(let item):
            itemsToDelete.removeAll(where: { $0.id == item.id })
        case .keep(let item):
            itemsToKeep.removeAll(where: { $0.id == item.id })
        }
        applyFilters()
    }
}
