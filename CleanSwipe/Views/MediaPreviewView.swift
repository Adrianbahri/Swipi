import SwiftUI
import Photos
import AVKit

struct MediaPreviewView: View {
    let item: MediaItem
    let onDelete: () -> Void
    @Environment(\.presentationMode) var presentationMode
    
    @State private var image: UIImage? = nil
    @State private var livePhoto: PHLivePhoto? = nil
    @State private var player: AVPlayer? = nil
    @State private var isPlaying = false
    @State private var isLivePhotoPlaying = false
    @State private var playerObserver: Any? = nil // Stores the NotificationCenter observer to prevent memory leaks
    
    // Dynamically calculate the aspect ratio of the media asset
    private var mediaAspectRatio: CGFloat {
        let width = CGFloat(item.asset.pixelWidth)
        let height = CGFloat(max(1, item.asset.pixelHeight))
        return width / height
    }
    
    var body: some View {
        ZStack {
            // Full Screen black background
            Color.black.ignoresSafeArea()
            
            // Media View centered in the screen
            GeometryReader { geo in
                ZStack {
                    if let livePhoto = livePhoto {
                        LivePhotoView(livePhoto: livePhoto, isPlaying: isLivePhotoPlaying)
                            .aspectRatio(mediaAspectRatio, contentMode: .fit)
                            .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                            .onLongPressGesture(minimumDuration: 0.15, perform: {
                                // Empty block, action is triggered via onPressingChanged
                            }, onPressingChanged: { pressing in
                                isLivePhotoPlaying = pressing
                            })
                            .overlay(
                                Image(systemName: "livephoto")
                                    .font(.system(size: 16))
                                    .foregroundColor(.white)
                                    .padding(8)
                                    .background(Color.black.opacity(0.5))
                                    .cornerRadius(6)
                                    .padding(12),
                                alignment: .topLeading
                            )
                    } else if let player = player {
                        ZStack {
                            VideoPlayer(player: player)
                                .disabled(true)
                                .aspectRatio(mediaAspectRatio, contentMode: .fit)
                                .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                            
                            // Custom Floating Play/Pause Overlay
                            if !isPlaying {
                                Button(action: {
                                    player.play()
                                    isPlaying = true
                                }) {
                                    ZStack {
                                        Circle()
                                            .fill(Color.black.opacity(0.6))
                                            .frame(width: 64, height: 64)
                                        Image(systemName: "play.fill")
                                            .font(.system(size: 28))
                                            .foregroundColor(.white)
                                            .offset(x: 3) // Center visual alignment
                                    }
                                }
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
                        .aspectRatio(mediaAspectRatio, contentMode: .fit)
                        .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                        .onAppear {
                            // Listen to video completion to reset states
                            // Save the observer to a state variable so we can clean it up on disappear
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
                    } else if let img = image {
                        Image(uiImage: img)
                            .resizable()
                            .aspectRatio(mediaAspectRatio, contentMode: .fit)
                            .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                    } else {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .frame(width: geo.size.width, height: geo.size.height)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height) // Centers contents in GeometryReader
            }
            .ignoresSafeArea()
            
            // Floating Top Information Overlay (Top-Left)
            VStack {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        if !item.filename.isEmpty {
                            Text(item.filename)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                        }
                        Text(item.formattedDate)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(.white.opacity(0.8))
                        
                        HStack(spacing: 6) {
                            Text(item.sizeString)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.orange)
                            Text("•")
                                .font(.system(size: 11))
                                .foregroundColor(.gray)
                            Text(subtitleText)
                                .font(.system(size: 11, weight: .regular))
                                .foregroundColor(.gray)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.7))
                    .cornerRadius(12)
                    .frame(maxWidth: UIScreen.main.bounds.width * 0.7, alignment: .leading)
                    .padding(.leading, 20)
                    .padding(.top, 60)
                    
                    Spacer()
                }
                Spacer()
            }
            
            // Floating Top Close Overlay (Top-Right)
            VStack {
                HStack(alignment: .top) {
                    Spacer()
                    
                    Button(action: {
                        dismissAndCleanup()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.black.opacity(0.6))
                            .clipShape(Circle())
                            .shadow(radius: 2)
                    }
                    .padding(.trailing, 20)
                    .padding(.top, 60)
                }
                Spacer()
            }
            
            // Floating Bottom Action Overlay
            VStack {
                Spacer()
                
                Button(action: {
                    deleteAndCleanup()
                }) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 56, height: 56)
                        .background(Color.red)
                        .clipShape(Circle())
                        .shadow(color: Color.red.opacity(0.4), radius: 8, x: 0, y: 4)
                }
                .padding(.bottom, 40)
            }
        }
        .onAppear {
            loadMedia()
        }
        .onDisappear {
            cleanupResources()
        }
        .preferredColorScheme(.dark)
    }
    
    private var subtitleText: String {
        if item.isVideo {
            return "Video • \(Int(item.duration))s"
        } else if item.isScreenshot {
            return "Screenshot"
        } else if item.asset.mediaSubtypes.contains(.photoLive) {
            return "Live Photo • Press & Hold"
        } else {
            return "Photo"
        }
    }
    
    private func dismissAndCleanup() {
        cleanupResources()
        presentationMode.wrappedValue.dismiss()
    }
    
    private func deleteAndCleanup() {
        cleanupResources()
        onDelete()
    }
    
    private func cleanupResources() {
        // Clean up observer to break retain cycles and allow deallocation
        if let observer = playerObserver {
            NotificationCenter.default.removeObserver(observer)
            playerObserver = nil
        }
        
        // Stop playback immediately and release player
        if let activePlayer = player {
            activePlayer.pause()
            self.player = nil
        }
    }
    
    private func loadMedia() {
        let manager = PHImageManager.default()
        
        // Load high-quality image preview in original full resolution
        let imageOptions = PHImageRequestOptions()
        imageOptions.isNetworkAccessAllowed = true
        imageOptions.deliveryMode = .highQualityFormat
        
        manager.requestImage(for: item.asset, targetSize: PHImageManagerMaximumSize, contentMode: .aspectFit, options: imageOptions) { result, _ in
            if let result = result {
                self.image = result
            }
        }
        
        // Load video player item if it's a video
        if item.isVideo {
            let videoOptions = PHVideoRequestOptions()
            videoOptions.isNetworkAccessAllowed = true
            videoOptions.deliveryMode = .highQualityFormat
            
            manager.requestPlayerItem(forVideo: item.asset, options: videoOptions) { playerItem, _ in
                if let playerItem = playerItem {
                    DispatchQueue.main.async {
                        self.player = AVPlayer(playerItem: playerItem)
                    }
                }
            }
        }
        
        // Load live photo asset if it's a live photo
        if item.asset.mediaSubtypes.contains(.photoLive) {
            let liveOptions = PHLivePhotoRequestOptions()
            liveOptions.isNetworkAccessAllowed = true
            liveOptions.deliveryMode = .highQualityFormat
            
            manager.requestLivePhoto(for: item.asset, targetSize: PHImageManagerMaximumSize, contentMode: .aspectFit, options: liveOptions) { livePhoto, _ in
                if let livePhoto = livePhoto {
                    DispatchQueue.main.async {
                        self.livePhoto = livePhoto
                    }
                }
            }
        }
    }
}
