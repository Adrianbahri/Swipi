import SwiftUI
import PhotosUI
import AVKit

// MARK: - Image Cache (prevents re-fetching images)
final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, UIImage>()
    
    private init() {
        cache.countLimit = 30 // Keep max 30 images in memory
        cache.totalCostLimit = 100 * 1024 * 1024 // 100MB cap
    }
    
    func get(_ key: String) -> UIImage? {
        return cache.object(forKey: key as NSString)
    }
    
    func set(_ key: String, image: UIImage) {
        cache.setObject(image, forKey: key as NSString, cost: image.jpegData(compressionQuality: 0.1)?.count ?? 0)
    }
}

// MARK: - SwipeCleanerView
struct SwipeCleanerView: View {
    @StateObject private var viewModel = SwipeCleanerViewModel()
    @ObservedObject private var queueManager = DeleteQueueManager.shared
    @State private var offset: CGSize = .zero
    @State private var isDragging = false
    @State private var showResetAlert = false
    
    let allMedia: [MediaItem]
    
    // Apple Design Colors
    let colorSurfaceBlack = Color.black
    let colorPrimary = Color(red: 0/255, green: 102/255, blue: 204/255)
    let colorSurfaceChip = Color(red: 210/255, green: 210/255, blue: 215/255, opacity: 0.2)
    
    var body: some View {
        ZStack {
            colorSurfaceBlack.ignoresSafeArea()
            
            VStack(spacing: 0) {
                if !viewModel.queue.isEmpty {
                    Spacer(minLength: 0)
                    
                    // Only render 1 visible card (no hidden cards wasting GPU)
                    ZStack {
                        // Preload next card thumbnail behind (lightweight, no video)
                        if viewModel.queue.count > 1 {
                            let nextItem = viewModel.queue[1]
                            MediaCardView(item: nextItem, isActive: false)
                                .equatable()
                                .id(nextItem.id)
                                .opacity(0) // Hidden but preloading image
                                .allowsHitTesting(false)
                        }
                        
                        // Top card (the only one that renders fully)
                        if let topItem = viewModel.queue.first {
                            MediaCardView(item: topItem, isActive: true)
                                .equatable()
                                .id(topItem.id)
                                .overlay(swipeStampOverlay)
                                .offset(x: offset.width, y: offset.height * 0.15)
                                .rotationEffect(.degrees(Double(offset.width / 35)))
                                .gesture(
                                    DragGesture()
                                        .onChanged { value in
                                            offset = value.translation
                                            if !isDragging { isDragging = true }
                                        }
                                        .onEnded { value in
                                            isDragging = false
                                            let threshold: CGFloat = 100
                                            if value.translation.width > threshold {
                                                withAnimation(.easeOut(duration: 0.25)) {
                                                    offset = CGSize(width: 600, height: 0)
                                                }
                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                                    viewModel.swipeRight(on: topItem)
                                                    offset = .zero
                                                }
                                            } else if value.translation.width < -threshold {
                                                withAnimation(.easeOut(duration: 0.25)) {
                                                    offset = CGSize(width: -600, height: 0)
                                                }
                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                                    viewModel.swipeLeft(on: topItem)
                                                    offset = .zero
                                                }
                                            } else {
                                                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                                    offset = .zero
                                                }
                                            }
                                        }
                                )
                        }
                    }
                    .padding(.horizontal, 0)
                        
                    Spacer(minLength: 0)
                    
                    // Controls (Minimalist Chips)
                    controlsBar
                    
                } else {
                    emptyState
                }
            }
        }
        .navigationTitle("Swipe Cleaner")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .alert(isPresented: $showResetAlert) {
            Alert(
                title: Text("Reset Swipe Progress?"),
                message: Text("This will reset all your swipe decisions (kept and queued) and start clean from the very beginning."),
                primaryButton: .destructive(Text("Reset")) {
                    viewModel.resetState(with: allMedia)
                },
                secondaryButton: .cancel()
            )
        }
        .onAppear {
            if viewModel.queue.isEmpty {
                viewModel.loadMedia(from: allMedia)
            }
        }
        .onDisappear {
            queueManager.enqueue(viewModel.itemsToDelete)
            queueManager.enqueueKept(viewModel.itemsToKeep.map(\.id))
            viewModel.itemsToDelete.removeAll()
            viewModel.itemsToKeep.removeAll()
        }
    }
    
    // MARK: - Extracted Subviews (reduces body complexity)
    
    private var swipeStampOverlay: some View {
        ZStack {
            // Left edge green gradient (KEEP) - visible when swiping left (negative offset)
            HStack {
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color(red: 52/255, green: 199/255, blue: 89/255, opacity: 0.5),
                        Color(red: 52/255, green: 199/255, blue: 89/255, opacity: 0.0)
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 100)
                Spacer()
            }
            .opacity(Double(-offset.width / 150))
            
            // Right edge red gradient (TRASH) - visible when swiping right (positive offset)
            HStack {
                Spacer()
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color.red.opacity(0.0),
                        Color.red.opacity(0.5)
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 100)
            }
            .opacity(Double(offset.width / 150))
        }
        .allowsHitTesting(false)
    }
    
    private var controlsBar: some View {
        HStack(spacing: 48) {
            // Keep (Left Swipe)
            Button(action: {
                if let item = viewModel.queue.first {
                    withAnimation(.easeOut(duration: 0.25)) {
                        offset = CGSize(width: -600, height: 0)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        viewModel.swipeLeft(on: item)
                        offset = .zero
                    }
                }
            }) {
                ZStack {
                    Circle()
                        .fill(Color(red: 52/255, green: 199/255, blue: 89/255))
                        .frame(width: 56, height: 56)
                    Image(systemName: "checkmark")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            
            // Undo
            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    viewModel.undoLastAction()
                }
            }) {
                Text("Undo")
                    .font(.system(size: 14, weight: .regular))
                    .tracking(-0.224)
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(colorSurfaceChip)
                    .clipShape(Capsule())
            }
            
            // Delete (Right Swipe)
            Button(action: {
                if let item = viewModel.queue.first {
                    withAnimation(.easeOut(duration: 0.25)) {
                        offset = CGSize(width: 600, height: 0)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        viewModel.swipeRight(on: item)
                        offset = .zero
                    }
                }
            }) {
                ZStack {
                    Circle()
                        .fill(colorPrimary.opacity(0.8))
                        .frame(width: 56, height: 56)
                    Image(systemName: "trash")
                        .font(.system(size: 20, weight: .regular))
                        .foregroundColor(.white)
                }
            }
        }
        .padding(.bottom, 48)
    }
    
    private var emptyState: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 64, weight: .light))
                .foregroundColor(colorPrimary)
            Text("You're all caught up.")
                .font(.system(size: 34, weight: .semibold))
                .tracking(-0.374)
                .foregroundColor(.white)
        }
    }
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            HStack(spacing: 16) {
                // Reset Swipe Progress Button
                Button(action: {
                    showResetAlert = true
                }) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(colorPrimary)
                }
                
                Menu {
                    Menu("Filter by Year") {
                        Button("All Years") {
                            viewModel.selectedYear = nil
                            viewModel.applyFilters()
                        }
                        ForEach(viewModel.availableYears, id: \.self) { year in
                            Button(String(year)) {
                                viewModel.selectedYear = year
                                viewModel.applyFilters()
                            }
                        }
                    }
                    
                    Menu("Filter by Album") {
                        Button("All Albums") {
                            viewModel.selectedAlbum = nil
                            viewModel.applyFilters()
                        }
                        ForEach(viewModel.availableAlbums, id: \.self) { album in
                            Button(album) {
                                viewModel.selectedAlbum = album
                                viewModel.applyFilters()
                            }
                        }
                    }
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor((viewModel.selectedYear != nil || viewModel.selectedAlbum != nil) ? Color(red: 52/255, green: 199/255, blue: 89/255) : colorPrimary)
                }
                
                NavigationLink(destination: DeleteQueueView()) {
                    let totalQueue = viewModel.itemsToDelete.count + queueManager.queuedItems.count
                    Text("Queue (\(totalQueue))")
                        .font(.system(size: 17, weight: .regular))
                        .tracking(-0.374)
                        .foregroundColor(totalQueue == 0 ? .gray : colorPrimary)
                }
            }
        }
    }
}

// MARK: - MediaCardView (Optimized)
struct MediaCardView: View, Equatable {
    static func == (lhs: MediaCardView, rhs: MediaCardView) -> Bool {
        return lhs.item.id == rhs.item.id && lhs.isActive == rhs.isActive
    }
    
    let item: MediaItem
    let isActive: Bool // Only active card loads video/live photo
    @State private var image: UIImage? = nil
    @State private var livePhoto: PHLivePhoto? = nil
    @State private var player: AVPlayer? = nil
    @State private var isPlaying = false
    @State private var isLivePhotoPlaying = false
    @State private var playerObserver: Any? = nil
    
    let colorSurfaceTile1 = Color(red: 39/255, green: 39/255, blue: 41/255)
    
    var body: some View {
        ZStack(alignment: .bottom) {
            colorSurfaceTile1
            
            GeometryReader { geo in
                if isActive, let livePhoto = livePhoto {
                    LivePhotoView(livePhoto: livePhoto, isPlaying: isLivePhotoPlaying)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .onLongPressGesture(minimumDuration: 0.15) {
                            // Empty completion
                        } onPressingChanged: { pressing in
                            isLivePhotoPlaying = pressing
                        }
                        .overlay(
                            Image(systemName: "livephoto")
                                .font(.system(size: 24))
                                .foregroundColor(.white)
                                .padding(12)
                                .shadow(radius: 4),
                            alignment: .topLeading
                        )
                } else if isActive, let player = player {
                    ZStack {
                        VideoPlayer(player: player)
                            .disabled(true)
                        
                        // Custom Floating Play/Pause Overlay covering the entire view area
                        if !isPlaying {
                            Color.black.opacity(0.15)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    player.play()
                                    isPlaying = true
                                }
                                .overlay(
                                    ZStack {
                                        Circle()
                                            .fill(Color.black.opacity(0.5))
                                            .frame(width: 80, height: 80)
                                        Image(systemName: "play.fill")
                                            .font(.system(size: 32))
                                            .foregroundColor(.white)
                                            .offset(x: 3) // Center visual alignment
                                    }
                                    .allowsHitTesting(false)
                                )
                        } else {
                            // Transparent overlay to catch tap and pause
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    player.pause()
                                    isPlaying = false
                                }
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .onAppear {
                        // Listen to video completion to reset states
                        let obs = NotificationCenter.default.addObserver(
                            forName: .AVPlayerItemDidPlayToEndTime,
                            object: player.currentItem,
                            queue: .main
                        ) { _ in
                            player.seek(to: .zero)
                            isPlaying = false
                        }
                        self.playerObserver = obs
                    }
                    .onDisappear {
                        if let observer = playerObserver {
                            NotificationCenter.default.removeObserver(observer)
                            playerObserver = nil
                        }
                        player.pause()
                        isPlaying = false
                    }
                } else if let img = image {
                    Image(uiImage: img)
                        .resizable()
                        .interpolation(.medium) // Faster rendering than .high
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                } else {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            
            // Text Content Bar
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    if !item.filename.isEmpty {
                        Text(item.filename)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white.opacity(0.9))
                            .lineLimit(1)
                    }
                    Text(item.formattedDate)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.gray)
                    
                    Text(item.sizeString)
                        .font(.system(size: 28, weight: .semibold))
                        .tracking(0.196)
                        .foregroundColor(.white)
                    
                    Text(mediaTypeLabel)
                        .font(.system(size: 14, weight: .regular))
                        .tracking(-0.224)
                        .foregroundColor(Color(white: 0.8))
                }
                Spacer()
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [Color.black.opacity(0.8), Color.black.opacity(0.0)]),
                    startPoint: .bottom,
                    endPoint: .top
                )
            )
        }
        .aspectRatio(min(CGFloat(item.asset.pixelWidth) / CGFloat(max(1, item.asset.pixelHeight)), 4.0 / 5.0), contentMode: .fit)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .onAppear {
            loadMedia()
        }
    }
    
    private var mediaTypeLabel: String {
        if item.isVideo {
            return "Video • \(Int(item.duration))s"
        } else if item.isScreenshot {
            return "Screenshot"
        } else {
            return "Photo"
        }
    }
    
    private var screenWidth: CGFloat {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene else {
            return 390
        }
        return windowScene.screen.bounds.width
    }
    
    private var screenScale: CGFloat {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene else {
            return 3.0
        }
        return windowScene.screen.scale
    }
    
    private func loadMedia() {
        // Check cache first
        if let cached = ImageCache.shared.get(item.id) {
            self.image = cached
            // If active and needs video/live photo, load those too
            if isActive {
                loadActiveMedia()
            }
            return
        }
        
        let width = self.screenWidth
        let scale = self.screenScale
        
        // Load thumbnail on background thread
        DispatchQueue.global(qos: .userInitiated).async {
            let manager = PHImageManager.default()
            let options = PHImageRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .highQualityFormat
            options.isSynchronous = false
            
            // Request optimized size (screen width, not full resolution)
            let targetPixelWidth = Int(width * scale)
            let targetSize = CGSize(width: targetPixelWidth, height: targetPixelWidth)
            
            manager.requestImage(for: item.asset, targetSize: targetSize, contentMode: .aspectFill, options: options) { result, _ in
                if let result = result {
                    ImageCache.shared.set(item.id, image: result)
                    DispatchQueue.main.async {
                        self.image = result
                    }
                }
            }
        }
        
        // Load video/live photo only for active card
        if isActive {
            loadActiveMedia()
        }
    }
    
    private func loadActiveMedia() {
        let manager = PHImageManager.default()
        let width = self.screenWidth
        let scale = self.screenScale
        
        if item.isVideo {
            DispatchQueue.global(qos: .userInitiated).async {
                let options = PHVideoRequestOptions()
                options.isNetworkAccessAllowed = true
                options.deliveryMode = .highQualityFormat
                manager.requestPlayerItem(forVideo: item.asset, options: options) { playerItem, _ in
                    if let playerItem = playerItem {
                        DispatchQueue.main.async {
                            self.player = AVPlayer(playerItem: playerItem)
                        }
                    }
                }
            }
        } else if item.asset.mediaSubtypes.contains(.photoLive) {
            DispatchQueue.global(qos: .userInitiated).async {
                let options = PHLivePhotoRequestOptions()
                options.isNetworkAccessAllowed = true
                options.deliveryMode = .highQualityFormat
                let targetPixelWidth = Int(width * scale)
                manager.requestLivePhoto(for: item.asset, targetSize: CGSize(width: targetPixelWidth, height: targetPixelWidth), contentMode: .aspectFill, options: options) { livePhoto, _ in
                    if let livePhoto = livePhoto {
                        DispatchQueue.main.async {
                            self.livePhoto = livePhoto
                        }
                    }
                }
            }
        }
    }
}

// MARK: - LivePhotoView (UIKit Bridge)
struct LivePhotoView: UIViewRepresentable {
    let livePhoto: PHLivePhoto
    let isPlaying: Bool
    
    func makeUIView(context: Context) -> PHLivePhotoView {
        let view = PHLivePhotoView()
        view.contentMode = .scaleAspectFill
        return view
    }
    
    func updateUIView(_ uiView: PHLivePhotoView, context: Context) {
        uiView.livePhoto = livePhoto
        if isPlaying {
            uiView.startPlayback(with: .full)
        } else {
            uiView.stopPlayback()
        }
    }
}
