import SwiftUI
import Photos
import AVKit
import UIKit

struct MediaPreviewView: View {
    let item: MediaItem
    var actionTitle: String = "Move to Delete Queue"
    var actionIcon: String = "trash.fill"
    var actionTint: Color = SwipiTheme.dangerRed
    let onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var image: UIImage? = nil
    @State private var livePhoto: PHLivePhoto? = nil
    @State private var player: AVPlayer? = nil
    @State private var isPlaying = false
    @State private var isLivePhotoPlaying = false
    @State private var playerObserver: Any? = nil

    // Pinch & Double-tap zoom state
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero
    @State private var lastPanOffset: CGSize = .zero
    @State private var hideChrome = false

    private var mediaAspectRatio: CGFloat {
        let width = CGFloat(item.asset.pixelWidth)
        let height = CGFloat(max(1, item.asset.pixelHeight))
        return width / height
    }

    private var resolutionLabel: String {
        "\(item.asset.pixelWidth) × \(item.asset.pixelHeight)"
    }

    var body: some View {
        ZStack {
            SwipiTheme.canvas.ignoresSafeArea()

            GeometryReader { geo in
                ZStack {
                    if let livePhoto = livePhoto {
                        LivePhotoView(livePhoto: livePhoto, isPlaying: isLivePhotoPlaying)
                            .aspectRatio(mediaAspectRatio, contentMode: .fit)
                            .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    hideChrome.toggle()
                                }
                            }
                            .onLongPressGesture(minimumDuration: 0.15, perform: {
                            }, onPressingChanged: { pressing in
                                isLivePhotoPlaying = pressing
                            })
                            .overlay(
                                Image(systemName: "livephoto")
                                    .font(.system(size: 16))
                                    .foregroundColor(.white)
                                    .padding(8)
                                    .background(Circle().fill(Color.black.opacity(0.55)))
                                    .padding(12),
                                alignment: .topLeading
                            )
                    } else if let player = player {
                        ZStack {
                            VideoPlayer(player: player)
                                .disabled(true)
                                .aspectRatio(mediaAspectRatio, contentMode: .fit)
                                .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)

                            if !isPlaying {
                                Button(action: {
                                    player.play()
                                    isPlaying = true
                                }) {
                                    ZStack {
                                        Circle()
                                            .fill(Color.black.opacity(0.6))
                                            .frame(width: 68, height: 68)
                                        Image(systemName: "play.fill")
                                            .font(.system(size: 26))
                                            .foregroundColor(.white)
                                            .offset(x: 3)
                                    }
                                }
                                .accessibilityLabel("Play video")
                            } else {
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
                            .scaleEffect(scale)
                            .offset(panOffset)
                            .gesture(
                                MagnificationGesture()
                                    .onChanged { value in
                                        let next = min(max(lastScale * value, 1.0), 4.0)
                                        scale = next
                                    }
                                    .onEnded { _ in
                                        lastScale = scale
                                        if scale <= 1.01 {
                                            resetZoom()
                                        }
                                    }
                            )
                            .simultaneousGesture(
                                scale > 1.01 ?
                                DragGesture()
                                    .onChanged { value in
                                        panOffset = CGSize(
                                            width: lastPanOffset.width + value.translation.width,
                                            height: lastPanOffset.height + value.translation.height
                                        )
                                    }
                                    .onEnded { _ in
                                        lastPanOffset = panOffset
                                    }
                                : nil
                            )
                            .onTapGesture(count: 2) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    if scale > 1.01 {
                                        resetZoom()
                                    } else {
                                        scale = 2.5
                                        lastScale = 2.5
                                    }
                                }
                            }
                            .onTapGesture(count: 1) {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    hideChrome.toggle()
                                }
                            }
                    } else {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: SwipiTheme.accentBlue))
                            .frame(width: geo.size.width, height: geo.size.height)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .ignoresSafeArea()

            // Safe-Area Compliant Top & Bottom Controls
            if !hideChrome {
                VStack {
                    HStack {
                        DarkCircleIconButton(icon: "xmark", accessibilityLabel: "Close preview") {
                            dismissAndCleanup()
                        }

                        Spacer()

                        if scale > 1.01 {
                            Button(action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    resetZoom()
                                }
                            }) {
                                Text("\(String(format: "%.1fx", scale)) · Reset")
                                    .font(.system(size: 12, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .frame(height: 36)
                                    .background(
                                        Capsule()
                                            .fill(.ultraThinMaterial)
                                            .overlay(Capsule().fill(Color.black.opacity(0.45)))
                                    )
                            }
                            .buttonStyle(AppleScaleButtonStyle())
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                    Spacer()

                    VStack(spacing: 12) {
                        // Floating Frosted Info Pill
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(SwipiTheme.accentBlueTint)
                                Image(systemName: item.isVideo ? "film" : (item.isScreenshot ? "camera.viewfinder" : "photo"))
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(SwipiTheme.linkBlueOnDark)
                            }
                            .frame(width: 38, height: 38)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.filename.isEmpty ? subtitleText : item.filename)
                                    .font(.system(size: 14, weight: .semibold))
                                    .tracking(-0.224)
                                    .foregroundColor(.white)
                                    .lineLimit(1)

                                Text("\(resolutionLabel) · \(item.formattedDate)")
                                    .font(.system(size: 12, weight: .regular))
                                    .monospacedDigit()
                                    .tracking(-0.12)
                                    .foregroundColor(.white.opacity(0.78))
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 6)

                            Text(item.sizeString)
                                .font(.system(size: 12, weight: .semibold))
                                .monospacedDigit()
                                .foregroundColor(SwipiTheme.onGreenInk)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(SwipiTheme.accentGreen))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            Capsule()
                                .fill(.ultraThinMaterial)
                                .overlay(Capsule().fill(Color.black.opacity(0.45)))
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                        )

                        AzurePillButton(
                            title: actionTitle,
                            icon: actionIcon,
                            tint: actionTint
                        ) {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            deleteAndCleanup()
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                }
                .transition(.opacity)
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

    private func resetZoom() {
        scale = 1.0
        lastScale = 1.0
        panOffset = .zero
        lastPanOffset = .zero
    }

    private var subtitleText: String {
        if item.isVideo {
            return "Video · \(Int(item.duration))s"
        } else if item.isScreenshot {
            return "Screenshot"
        } else if item.asset.mediaSubtypes.contains(.photoLive) {
            return "Live Photo · Hold to play"
        } else {
            return "Photo"
        }
    }

    private func dismissAndCleanup() {
        cleanupResources()
        dismiss()
    }

    private func deleteAndCleanup() {
        cleanupResources()
        onDelete()
    }

    private func cleanupResources() {
        if let observer = playerObserver {
            NotificationCenter.default.removeObserver(observer)
            playerObserver = nil
        }
        if let activePlayer = player {
            activePlayer.pause()
            self.player = nil
        }
    }

    private func loadMedia() {
        let manager = PHImageManager.default()

        let imageOptions = PHImageRequestOptions()
        imageOptions.isNetworkAccessAllowed = true
        imageOptions.deliveryMode = .highQualityFormat

        manager.requestImage(for: item.asset, targetSize: PHImageManagerMaximumSize, contentMode: .aspectFit, options: imageOptions) { result, _ in
            if let result = result {
                self.image = result
            }
        }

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
