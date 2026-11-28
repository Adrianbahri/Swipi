import Foundation
import Combine
import SwiftUI

enum MediaFilter {
    case largestFiles
    case screenshots
    case largeVideos
    case whatsapp
}

enum MediaSortOption: String, CaseIterable, Identifiable {
    case largest = "Largest First"
    case newest = "Newest First"
    case oldest = "Oldest First"

    var id: String { rawValue }
}

class MediaListViewModel: ObservableObject {
    @Published var items: [MediaItem] = []
    @Published var selectedItems: Set<MediaItem> = []
    @Published var isLoading = true
    @Published var sortOption: MediaSortOption

    let filterType: MediaFilter
    private var sourceMedia: [MediaItem]
    private var cancellables = Set<AnyCancellable>()

    init(filterType: MediaFilter, allMedia: [MediaItem]) {
        self.filterType = filterType
        self.sourceMedia = allMedia
        switch filterType {
        case .largestFiles, .largeVideos:
            self.sortOption = .largest
        case .screenshots, .whatsapp:
            self.sortOption = .newest
        }

        // Keep list synchronized whenever items are queued, restored, or permanently deleted
        DeleteQueueManager.shared.$queuedItems
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshFilteredItems(animated: true)
            }
            .store(in: &cancellables)

        DeleteQueueManager.shared.itemsPermanentlyDeleted
            .receive(on: DispatchQueue.main)
            .sink { [weak self] deletedIDs in
                guard let self = self else { return }
                self.sourceMedia.removeAll { deletedIDs.contains($0.id) }
                self.refreshFilteredItems(animated: true)
            }
            .store(in: &cancellables)

        self.loadItems()
    }

    private func loadItems() {
        self.isLoading = true

        // Slight delay (0.25s) lets the push transition stay at 120 FPS
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.refreshFilteredItems(animated: true)
        }
    }

    func setSortOption(_ option: MediaSortOption) {
        guard sortOption != option else { return }
        sortOption = option
        refreshFilteredItems(animated: true)
    }

    private func refreshFilteredItems(animated: Bool) {
        let queuedIDs = DeleteQueueManager.shared.queuedItemIDs
        let media = self.sourceMedia
        let filter = self.filterType
        let sort = self.sortOption

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var filtered: [MediaItem]
            switch filter {
            case .largestFiles:
                filtered = media.filter { !queuedIDs.contains($0.id) }
            case .screenshots:
                filtered = media.filter { $0.isScreenshot && !queuedIDs.contains($0.id) }
            case .largeVideos:
                filtered = media.filter { $0.isVideo && !queuedIDs.contains($0.id) }
            case .whatsapp:
                filtered = media.filter { $0.isWhatsApp && !queuedIDs.contains($0.id) }
            }

            switch sort {
            case .largest:
                filtered.sort { $0.size > $1.size }
            case .newest:
                filtered.sort { ($0.creationDate ?? .distantPast) > ($1.creationDate ?? .distantPast) }
            case .oldest:
                filtered.sort { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }
            }

            DispatchQueue.main.async {
                guard let self = self else { return }
                let validIDs = Set(filtered.map(\.id))
                self.selectedItems = self.selectedItems.filter { validIDs.contains($0.id) }

                if animated {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        self.items = filtered
                        self.isLoading = false
                    }
                } else {
                    self.items = filtered
                    self.isLoading = false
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
