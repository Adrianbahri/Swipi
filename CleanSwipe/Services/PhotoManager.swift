import Foundation
import Photos
import Combine

class PhotoManager: ObservableObject {
    @Published var authorizationStatus: PHAuthorizationStatus = .notDetermined
    
    static let shared = PhotoManager()
    
    // Size cache for instant re-launch
    private let sizesCacheKey = "cachedAssetSizes"
    private var sizesCache: [String: Int64] = [:]
    private let filenameCacheKey = "cachedAssetFilenames"
    private var filenameCache: [String: String] = [:]
    
    private init() {
        self.authorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        loadSizesCache()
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
    
    private let sizeFetchQueue = DispatchQueue(label: "com.cleanswipe.sizefetch", qos: .background)
    
    func fetchAllMedia(
        onInitialLoad: @escaping ([MediaItem]) -> Void,
        onSizesUpdated: @escaping ([String: Int64]) -> Void,
        onComplete: @escaping () -> Void
    ) {
        // Run the initial light fetch on a high-priority queue to keep UI snappy
        DispatchQueue.global(qos: .userInteractive).async { [weak self] in
            guard let self = self else { return }
            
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
            self.sizeFetchQueue.async { [weak self] in
                guard let self = self else { return }
                
                var newSizes: [String: Int64] = [:]
                var newFilenames: [String: String] = [:]
                var batchSizes: [String: Int64] = [:]
                
                let batchSize = 30
                var processedCount = 0
                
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
                    batchSizes[assetID] = size
                    
                    processedCount += 1
                    
                    // Periodically notify UI to update sizes of loaded media
                    if processedCount % batchSize == 0 || processedCount == assetsToProcess.count {
                        let currentBatch = batchSizes
                        batchSizes.removeAll()
                        
                        DispatchQueue.main.async {
                            onSizesUpdated(currentBatch)
                        }
                    }
                    
                    // Introduce a tiny sleep of 1ms between queries to keep the device cool and let other disk I/O proceed
                    usleep(1000)
                }
                
                // Update internal caches and save
                DispatchQueue.main.async {
                    self.sizesCache.merge(newSizes) { _, new in new }
                    self.filenameCache.merge(newFilenames) { _, new in new }
                    self.saveSizesCache()
                    onComplete()
                }
            }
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
    
    // MARK: - Size Cache Persistence
    
    private func loadSizesCache() {
        if let data = UserDefaults.standard.data(forKey: sizesCacheKey),
           let decoded = try? JSONDecoder().decode([String: Int64].self, from: data) {
            self.sizesCache = decoded
        }
        if let data = UserDefaults.standard.data(forKey: filenameCacheKey),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            self.filenameCache = decoded
        }
    }
    
    private func saveSizesCache() {
        DispatchQueue.global(qos: .utility).async {
            if let encoded = try? JSONEncoder().encode(self.sizesCache) {
                UserDefaults.standard.set(encoded, forKey: self.sizesCacheKey)
            }
            if let encoded = try? JSONEncoder().encode(self.filenameCache) {
                UserDefaults.standard.set(encoded, forKey: self.filenameCacheKey)
            }
        }
    }
}
