import SwiftUI
import Photos

struct DeleteQueueView: View {
    @ObservedObject private var queueManager = DeleteQueueManager.shared
    @State private var isDeleting = false
    @Environment(\.presentationMode) var presentationMode
    
    // Apple Design Colors
    let colorSurfaceBlack = Color.black
    let colorSurfaceTile1 = Color(red: 39/255, green: 39/255, blue: 41/255)
    let colorPrimary = Color(red: 0/255, green: 102/255, blue: 204/255)
    let colorBodyMuted = Color(red: 204/255, green: 204/255, blue: 204/255)
    let colorHairline = Color.white.opacity(0.08)
    
    var body: some View {
        ZStack {
            colorSurfaceBlack.ignoresSafeArea()
            
            if queueManager.queuedItems.isEmpty {
                VStack(spacing: 24) {
                    Image(systemName: "tray")
                        .font(.system(size: 64, weight: .light))
                        .foregroundColor(colorBodyMuted)
                    Text("Queue is empty")
                        .font(.system(size: 28, weight: .semibold))
                        .tracking(0.196)
                        .foregroundColor(.white)
                }
            } else {
                VStack(spacing: 0) {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(queueManager.queuedItems), id: \.id) { item in
                                queueRow(for: item)
                                
                                Divider()
                                    .background(colorHairline)
                                    .padding(.leading, 100) // Indent divider past thumbnail
                            }
                        }
                        .padding(.top, 16)
                    }
                    
                    bottomActionPanel
                }
            }
        }
        .navigationTitle("Delete Queue")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if !queueManager.queuedItems.isEmpty {
                    Button("Clear All") {
                        withAnimation {
                            queueManager.clearQueue()
                        }
                    }
                    .foregroundColor(colorPrimary)
                }
            }
        }
    }
    
    private func queueRow(for item: MediaItem) -> some View {
        HStack(spacing: 16) {
            QueueThumbnailView(asset: item.asset)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(item.sizeString)
                    .font(.system(size: 17, weight: .semibold))
                    .tracking(-0.374)
                    .foregroundColor(.white)
                
                Text(item.isVideo ? "Video • \(Int(item.duration))s" : (item.isScreenshot ? "Screenshot" : "Photo"))
                    .font(.system(size: 14, weight: .regular))
                    .tracking(-0.224)
                    .foregroundColor(colorBodyMuted)
            }
            
            Spacer()
            
            // Restore/Keep button
            Button(action: {
                withAnimation {
                    queueManager.dequeue([item])
                }
            }) {
                Text("Keep")
                    .font(.system(size: 14, weight: .regular))
                    .tracking(-0.224)
                    .foregroundColor(colorPrimary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(colorPrimary.opacity(0.15))
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 24)
    }
    
    private var bottomActionPanel: some View {
        VStack(spacing: 16) {
            Text("Total to free up: \(formatBytes(queueManager.totalSize))")
                .font(.system(size: 14, weight: .semibold))
                .tracking(-0.224)
                .foregroundColor(colorBodyMuted)
            
            Button(action: {
                deleteItems()
            }) {
                if isDeleting {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    Text("Delete \(queueManager.queuedItems.count) Items")
                        .font(.system(size: 17, weight: .regular))
                        .tracking(-0.374)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.red)
            .foregroundColor(.white)
            .clipShape(Capsule())
            .disabled(isDeleting)
        }
        .padding(24)
        .background(colorSurfaceTile1)
        .shadow(color: Color.black.opacity(0.3), radius: 20, x: 0, y: -10)
    }
    
    private func deleteItems() {
        isDeleting = true
        let assets = queueManager.queuedItems.map { $0.asset }
        PhotoManager.shared.deleteAssets(assets) { success, error in
            DispatchQueue.main.async {
                isDeleting = false
                if success {
                    queueManager.clearQueue()
                    presentationMode.wrappedValue.dismiss()
                } else {
                    print("Delete failed or cancelled: \(String(describing: error))")
                }
            }
        }
    }
    
    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

struct QueueThumbnailView: View {
    let asset: PHAsset
    @State private var image: UIImage? = nil
    
    var body: some View {
        Group {
            if let img = image {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(red: 39/255, green: 39/255, blue: 41/255)
            }
        }
        .frame(width: 60, height: 60)
        .cornerRadius(8)
        .onAppear {
            let manager = PHImageManager.default()
            let options = PHImageRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .opportunistic
            
            manager.requestImage(for: asset, targetSize: CGSize(width: 150, height: 150), contentMode: .aspectFill, options: options) { result, _ in
                if let result = result {
                    self.image = result
                }
            }
        }
    }
}
