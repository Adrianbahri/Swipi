import Foundation
import Photos
import Combine

class PhotoManager: ObservableObject {
    @Published var authorizationStatus: PHAuthorizationStatus = .notDetermined
    
    static let shared = PhotoManager()
    
    // Dedicated disk cache in Library/Caches so UserDefaults never bloats cold launch on the main thread
    private let legacySizesCacheKey = "cachedAssetSizes"
    private let legacyFilenameCacheKey = "cachedAssetFilenames"
    private var sizesCache: [String: Int64] = [:]
    private var filenameCache: [String: String] = [:]
    private var isFetching = false

    private struct DiskMediaCache: Codable {
        let sizes: [String: Int64]
        let filenames: [String: String]
    }

    private var cacheFileURL: URL {
        let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return cachesDir.appendingPathComponent("swipi_media_cache.plist")
    }
    
    private init() {
        self.authorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        sizeFetchQueue.async { self.loadSizesCache() }
    }
    
    func requestPermission(completion: @escaping (Bool) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            DispatchQueue.main.async {
                self.authorizationStatus = status
                completion(status == .authorized || status == .limited)
            }
        }
    }
    
    // MARK: - Photo Loading & Size Calculation (Optimized)
    
    private let sizeFetchQueue = DispatchQueue(label: "com.cleanswipe.sizefetch", qos: .utility)
    
    func fetchAllMedia(
        onInitialLoad: @escaping ([MediaItem]) -> Void,
        onSizesUpdated: @escaping ([String: Int64]) -> Void,
        onComplete: @escaping () -> Void
    ) {
        sizeFetchQueue.async { [weak self] in
            guard let self = self, !self.isFetching else { return }
            self.isFetching = true
            defer { self.isFetching = false }
            
            let fetchOptions = PHFetchOptions()
            fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            
            let allAssets = PHAsset.fetchAssets(with: fetchOptions)
            let totalCount = allAssets.count
            
            // Detect WhatsApp Album collections quickly
            let collectionList = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: nil)
            var whatsappAssetIDs = Set<String>()
            
            collectionList.enumerateObjects { (album, _, stop) in
                if album.localizedTitle?.lowercased() == "whatsapp" {
                    let waAssets = PHAsset.fetchAssets(in: album, options: nil)
                    waAssets.enumerateObjects { (asset, _, _) in
                        whatsappAssetIDs.insert(asset.localIdentifier)
                    }
                    stop.pointee = true
                }
            }
            
            // Local caches reference
            let cachedSizes = self.sizesCache
            let cachedFilenames = self.filenameCache
            
            // Instantly create MediaItems using cached values or default/empty values
            var initialItems: [MediaItem] = []
            initialItems.reserveCapacity(totalCount)
            
            var assetsToProcess: [PHAsset] = []
            
            for index in 0..<totalCount {
                let asset = allAssets.object(at: index)
                let assetID = asset.localIdentifier
                
                let size: Int64
                let filename: String
                
                if let cachedSize = cachedSizes[assetID],
                   let cachedFilename = cachedFilenames[assetID] {
                    size = cachedSize
                    filename = cachedFilename
                } else {
                    size = 0
                    filename = ""
                    assetsToProcess.append(asset)
                }
                
                let lowercasedFilename = filename.lowercased()
                let isWhatsApp = whatsappAssetIDs.contains(assetID) ||
                                 lowercasedFilename.contains("whatsapp") ||
                                 lowercasedFilename.hasPrefix("wa") ||
                                 lowercasedFilename.contains("-wa") ||
                                 lowercasedFilename.contains("_wa")
                
                let item = MediaItem(asset: asset, size: size, isWhatsApp: isWhatsApp, filename: filename)
                initialItems.append(item)
            }
            
            // Deliver initial items to the UI immediately
            DispatchQueue.main.async {
                onInitialLoad(initialItems)
            }
            
            // If there are no assets to process, we are done
            if assetsToProcess.isEmpty {
                DispatchQueue.main.async {
                    onComplete()
                }
                return
            }
            
            // Process uncached assets serially in the background
            var newSizes: [String: Int64] = [:]
            var newFilenames: [String: String] = [:]

            for asset in assetsToProcess {
                let assetID = asset.localIdentifier

                // Fetch resources for this asset
                let resourceArray = PHAssetResource.assetResources(for: asset)
                let size = resourceArray.reduce(0) { (result, resource) -> Int64 in
                    let fileSize = resource.value(forKey: "fileSize") as? Int64 ?? 0
                    return result + fileSize
                }
                let filename = resourceArray.first?.originalFilename ?? ""

                newSizes[assetID] = size
                newFilenames[assetID] = filename
            }

            self.sizesCache.merge(newSizes) { _, new in new }
            self.filenameCache.merge(newFilenames) { _, new in new }
            DispatchQueue.main.async {
                onSizesUpdated(newSizes)
                onComplete()
            }
            self.saveSizesCache()
        }
    }
    
    func deleteAssets(_ assets: [PHAsset], completion: @escaping (Bool, Error?) -> Void) {
        PHPhotoLibrary.shared().performChanges({
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        }) { success, error in
            DispatchQueue.main.async {
                completion(success, error)
            }
        }
    }
    
    // MARK: - Size Cache Persistence (Binary Plist in Caches, Off Main Thread)

    private func loadSizesCache() {
        let url = cacheFileURL
        if let data = try? Data(contentsOf: url),
           let decoded = try? PropertyListDecoder().decode(DiskMediaCache.self, from: data) {
            self.sizesCache = decoded.sizes
            self.filenameCache = decoded.filenames
            return
        }

        // One-time migration from legacy UserDefaults keys so future cold launches stay fast
        var migrated = false
        if let data = UserDefaults.standard.data(forKey: legacySizesCacheKey),
           let decoded = try? JSONDecoder().decode([String: Int64].self, from: data) {
            self.sizesCache = decoded
            migrated = true
        }
        if let data = UserDefaults.standard.data(forKey: legacyFilenameCacheKey),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            self.filenameCache = decoded
            migrated = true
        }
        if migrated {
            saveSizesCache()
            UserDefaults.standard.removeObject(forKey: legacySizesCacheKey)
            UserDefaults.standard.removeObject(forKey: legacyFilenameCacheKey)
        }
    }

    private func saveSizesCache() {
        let payload = DiskMediaCache(sizes: self.sizesCache, filenames: self.filenameCache)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        if let encoded = try? encoder.encode(payload) {
            try? encoded.write(to: cacheFileURL, options: .atomic)
        }
    }
}
