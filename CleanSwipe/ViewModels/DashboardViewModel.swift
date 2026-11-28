import Foundation
import Combine

enum LibraryTimeframe: String, CaseIterable, Identifiable {
    case week = "7D"
    case month = "30D"
    case year = "1Y"
    case all = "All"

    var id: String { rawValue }
}

struct ActivityBucket: Identifiable, Equatable {
    let id: String
    let label: String
    let fullLabel: String
    let itemCount: Int
    let totalBytes: Int64
}

class DashboardViewModel: ObservableObject {
    @Published var totalPhotos: Int = 0
    @Published var totalVideos: Int = 0
    @Published var totalScreenshots: Int = 0
    @Published var totalWhatsApp: Int = 0
    @Published var totalItemCount: Int = 0

    @Published var photosSize: Int64 = 0
    @Published var videosSize: Int64 = 0
    @Published var screenshotsSize: Int64 = 0
    @Published var whatsappSize: Int64 = 0

    @Published var totalSize: Int64 = 0
    @Published var potentialCleanupSize: Int64 = 0

    @Published var isLoading: Bool = true
    @Published var isLoadingSizes: Bool = false

    // Stored non-@Published so updating 10k+ items never triggers per-element SwiftUI diffs
    private(set) var allMedia: [MediaItem] = []

    private var hasAnalyzed = false
    private var isResolvingInitialQueue = false
    private var statsGeneration = 0
    private let statsQueue = DispatchQueue(label: "com.cleanswipe.dashboard.stats", qos: .userInitiated)
    private var cancellables = Set<AnyCancellable>()

    private struct ComputedStats {
        let photos: Int
        let videos: Int
        let screenshots: Int
        let whatsapp: Int
        let itemCount: Int
        let photosSize: Int64
        let videosSize: Int64
        let screenshotsSize: Int64
        let whatsappSize: Int64
        let totalSize: Int64
    }

    init() {
        // React immediately whenever items are queued or restored ("Keep") in DeleteQueueManager
        DeleteQueueManager.shared.$queuedItems
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self = self, !self.isResolvingInitialQueue else { return }
                self.recalculateStatsAsync()
            }
            .store(in: &cancellables)

        // Purge permanently deleted assets immediately without requiring app restart
        DeleteQueueManager.shared.itemsPermanentlyDeleted
            .receive(on: DispatchQueue.main)
            .sink { [weak self] deletedIDs in
                guard let self = self else { return }
                self.allMedia.removeAll { deletedIDs.contains($0.id) }
                self.recalculateStatsAsync()
            }
            .store(in: &cancellables)
    }

    func analyzeGallery(force: Bool = false) {
        if !force && hasAnalyzed { return }
        self.isLoading = true
        var fetchFinished = false

        PhotoManager.shared.fetchAllMedia(
            onInitialLoad: { [weak self] items in
                guard let self = self else { return }
                self.allMedia = items

                // Resolve queued items without triggering a redundant stats pass
                self.isResolvingInitialQueue = true
                DeleteQueueManager.shared.resolveQueue(with: items)
                self.isResolvingInitialQueue = false

                self.recalculateStatsAsync { [weak self] in
                    guard let self = self else { return }
                    self.isLoading = false
                    self.isLoadingSizes = !fetchFinished
                }
            },
            onSizesUpdated: { [weak self] updatedSizes in
                guard let self = self else { return }
                let currentItems = self.allMedia
                let queuedIDs = DeleteQueueManager.shared.queuedItemIDs
                self.statsGeneration += 1
                let generation = self.statsGeneration

                self.statsQueue.async { [weak self] in
                    var updatedItems = currentItems
                    for i in 0..<updatedItems.count {
                        let oldItem = updatedItems[i]
                        if let size = updatedSizes[oldItem.id] {
                            updatedItems[i] = MediaItem(
                                asset: oldItem.asset,
                                size: size,
                                isWhatsApp: oldItem.isWhatsApp,
                                filename: oldItem.filename
                            )
                        }
                    }
                    let stats = Self.computeStats(items: updatedItems, queuedIDs: queuedIDs)

                    DispatchQueue.main.async {
                        guard let self = self, self.statsGeneration == generation else { return }
                        self.allMedia = updatedItems
                        self.apply(stats)
                    }
                }
            },
            onComplete: { [weak self] in
                fetchFinished = true
                guard let self = self else { return }
                self.isLoadingSizes = false
                self.hasAnalyzed = true
            }
        )
    }

    private func recalculateStatsAsync(completion: (() -> Void)? = nil) {
        let itemsSnapshot = self.allMedia
        let queuedIDs = DeleteQueueManager.shared.queuedItemIDs
        self.statsGeneration += 1
        let generation = self.statsGeneration

        statsQueue.async { [weak self] in
            let stats = Self.computeStats(items: itemsSnapshot, queuedIDs: queuedIDs)
            DispatchQueue.main.async {
                guard let self = self else { return }
                if self.statsGeneration == generation {
                    self.apply(stats)
                }
                completion?()
            }
        }
    }

    private static func computeStats(items: [MediaItem], queuedIDs: Set<String>) -> ComputedStats {
        var photos = 0
        var videos = 0
        var screenshots = 0
        var whatsapp = 0
        var itemCount = 0

        var pSize: Int64 = 0
        var vSize: Int64 = 0
        var sSize: Int64 = 0
        var wSize: Int64 = 0
        var totalSize: Int64 = 0

        let hasQueue = !queuedIDs.isEmpty

        for item in items {
            if hasQueue && queuedIDs.contains(item.id) { continue }
            itemCount += 1
            totalSize += item.size

            if item.isVideo {
                videos += 1
                vSize += item.size
            } else if item.isScreenshot {
                screenshots += 1
                sSize += item.size
            } else {
                photos += 1
                pSize += item.size
            }

            if item.isWhatsApp {
                whatsapp += 1
                wSize += item.size
            }
        }

        return ComputedStats(
            photos: photos,
            videos: videos,
            screenshots: screenshots,
            whatsapp: whatsapp,
            itemCount: itemCount,
            photosSize: pSize,
            videosSize: vSize,
            screenshotsSize: sSize,
            whatsappSize: wSize,
            totalSize: totalSize
        )
    }

    private func apply(_ stats: ComputedStats) {
        self.totalPhotos = stats.photos
        self.totalVideos = stats.videos
        self.totalScreenshots = stats.screenshots
        self.totalWhatsApp = stats.whatsapp
        self.totalItemCount = stats.itemCount
        self.photosSize = stats.photosSize
        self.videosSize = stats.videosSize
        self.screenshotsSize = stats.screenshotsSize
        self.whatsappSize = stats.whatsappSize
        self.totalSize = stats.totalSize
    }

    var totalSizeFormatted: String {
        Self.formatBytes(totalSize)
    }

    var potentialCleanupFormatted: String {
        Self.formatBytes(potentialCleanupSize)
    }

    private static let sharedByteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter
    }()

    static func formatBytes(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 MB" }
        return sharedByteFormatter.string(fromByteCount: bytes)
    }
}
