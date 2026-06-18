import Foundation
import Combine

class DeleteQueueManager: ObservableObject {
    static let shared = DeleteQueueManager()
    
    @Published var queuedItems: Set<MediaItem> = []
    @Published var keptItemIDs: Set<String> = []
    
    var pendingQueuedIDs: Set<String> = []
    
    private init() {
        loadFromUserDefaults()
    }
    
    private func saveToUserDefaults() {
        let queuedIDs = Array(queuedItems.map { $0.id })
        UserDefaults.standard.set(queuedIDs, forKey: "queuedItemIDs")
        UserDefaults.standard.set(Array(keptItemIDs), forKey: "keptItemIDs")
    }
    
    private func loadFromUserDefaults() {
        let kept = UserDefaults.standard.stringArray(forKey: "keptItemIDs") ?? []
        self.keptItemIDs = Set(kept)
        self.pendingQueuedIDs = Set(UserDefaults.standard.stringArray(forKey: "queuedItemIDs") ?? [])
    }
    
    func resolveQueue(with allMedia: [MediaItem]) {
        if !pendingQueuedIDs.isEmpty {
            let matched = allMedia.filter { pendingQueuedIDs.contains($0.id) }
            self.queuedItems = Set(matched)
            self.pendingQueuedIDs.removeAll()
            saveToUserDefaults()
        }
    }
    
    func enqueue(_ items: [MediaItem]) {
        for item in items {
            queuedItems.insert(item)
        }
        saveToUserDefaults()
    }
    
    func dequeue(_ items: [MediaItem]) {
        for item in items {
            queuedItems.remove(item)
        }
        saveToUserDefaults()
    }
    
    func clearQueue() {
        queuedItems.removeAll()
        saveToUserDefaults()
    }
    
    func enqueueKept(_ ids: [String]) {
        for id in ids {
            keptItemIDs.insert(id)
        }
        saveToUserDefaults()
    }
    
    func resetSwipeState() {
        keptItemIDs.removeAll()
        queuedItems.removeAll()
        saveToUserDefaults()
    }
    
    var totalSize: Int64 {
        queuedItems.reduce(0) { $0 + $1.size }
    }
}
