import SwiftUI
import PhotosUI
import AVKit
import UIKit

// MARK: - Image Cache (prevents re-fetching images)
final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 30
        cache.totalCostLimit = 100 * 1024 * 1024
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
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var offset: CGSize = .zero
    @State private var isDragging = false
    @State private var isCommitting = false
    @State private var didPassThreshold = false
    @State private var queueBadgePop = false
    @State private var showResetAlert = false
    @State private var fullscreenItem: MediaItem? = nil
    @State private var actionFeedbackColor: Color? = nil

    let allMedia: [MediaItem]

    private let swipeThreshold: CGFloat = 100
    private let vividTrashRed = Color(red: 235/255, green: 56/255, blue: 42/255)

    private var totalQueueCount: Int {
        viewModel.itemsToDelete.count + queueManager.queuedItems.count
    }

    private var hasActiveFilter: Bool {
        viewModel.selectedYear != nil || viewModel.selectedAlbum != nil
    }

    /// -1.0 (full KEEP / green left) ... 0 ... +1.0 (full TRASH / red right)
    private var swipeRatio: CGFloat {
        max(-1.0, min(1.0, offset.width / swipeThreshold))
    }

    private var keepProgress: CGFloat {
        max(0, -swipeRatio)
    }

    private var trashProgress: CGFloat {
        max(0, swipeRatio)
    }

    private var activeEdgeColor: Color {
        if trashProgress > 0.05 { return vividTrashRed }
        if keepProgress > 0.05 { return SwipiTheme.accentGreen }
        return .clear
    }

    private var sessionProgress: Double {
        let processed = viewModel.itemsToDelete.count + viewModel.itemsToKeep.count
        let total = max(processed + viewModel.queue.count, 1)
        return min(1.0, Double(processed) / Double(total))
    }

    var body: some View {
        ZStack {
            SwipiTheme.canvas.ignoresSafeArea()

            // Flat Reactive Green / Orange-Red Theme Tint Wash
            ZStack {
                if keepProgress > 0.02 {
                    SwipiTheme.accentGreen
                        .opacity(Double(keepProgress) * 0.16)
                        .ignoresSafeArea()
                }

                if trashProgress > 0.02 {
                    vividTrashRed
                        .opacity(Double(trashProgress) * 0.18)
                        .ignoresSafeArea()
                }

                if let flashColor = actionFeedbackColor {
                    flashColor
                        .opacity(0.14)
                        .ignoresSafeArea()
                        .transition(.opacity)
                }
            }
            .allowsHitTesting(false)

            VStack(spacing: 10) {
                topNavBar
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                // Flat Solid Session Progress Bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(SwipiTheme.tileSurface)
                        Capsule()
                            .fill(SwipiTheme.accentGreen)
                            .frame(width: max(sessionProgress > 0 ? 12 : 0, geo.size.width * sessionProgress))
                            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: sessionProgress)
                    }
                }
                .frame(height: 4)
                .padding(.horizontal, 16)

                if !viewModel.queue.isEmpty {
                    // Photography-First Swipeable Frame with Reactive Colored Rim & Glow
                    ZStack {
                        // Next card rises smoothly as top card is dragged
                        if viewModel.queue.count > 1 {
                            let nextItem = viewModel.queue[1]
                            let lift = min(abs(offset.width) / swipeThreshold, 1.0)
                            MediaCardView(item: nextItem, isActive: false, onFullscreen: {})
                                .equatable()
                                .id(nextItem.id)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .scaleEffect(reduceMotion ? 1 : 0.94 + 0.06 * lift)
                                .offset(y: reduceMotion ? 0 : 12 * (1 - lift))
                                .opacity(0.65 + 0.35 * Double(lift))
                                .accessibilityHidden(true)
                                .allowsHitTesting(false)
                        }

                        if let topItem = viewModel.queue.first {
                            let activeIntensity = max(keepProgress, trashProgress)
                            MediaCardView(
                                item: topItem,
                                isActive: true,
                                onFullscreen: {
                                    fullscreenItem = topItem
                                }
                            )
                            .equatable()
                            .id(topItem.id)
                            .overlay(swipeStampOverlay)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(
                                        activeEdgeColor.opacity(Double(activeIntensity) * 0.95),
                                        lineWidth: activeIntensity > 0.05 ? 3 : 0
                                    )
                            )
                            .offset(x: offset.width, y: offset.height * 0.16)
                            .rotationEffect(.degrees(Double(offset.width / 26)))
                            .scaleEffect(1.0 - min(0.03, activeIntensity * 0.02))
                            .gesture(
                                DragGesture(minimumDistance: 10)
                                    .onChanged { value in
                                        guard !isCommitting else { return }
                                        offset = value.translation
                                        if !isDragging { isDragging = true }

                                        let crossed = abs(value.translation.width) >= swipeThreshold
                                        if crossed != didPassThreshold {
                                            didPassThreshold = crossed
                                            UIImpactFeedbackGenerator(style: crossed ? .medium : .soft).impactOccurred()
                                        }
                                    }
                                    .onEnded { value in
                                        isDragging = false
                                        didPassThreshold = false
                                        if value.translation.width > swipeThreshold {
                                            performSwipe(on: topItem, delete: true)
                                        } else if value.translation.width < -swipeThreshold {
                                            performSwipe(on: topItem, delete: false)
                                        } else {
                                            withAnimation(.spring(response: 0.32, dampingFraction: 0.68)) {
                                                offset = .zero
                                            }
                                        }
                                    }
                            )
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(maxHeight: .infinity)

                    controlsBar
                        .padding(.horizontal, 20)
                        .padding(.bottom, 16)
                } else {
                    emptyState
                }
            }
        }
        .disabled(isCommitting)
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(item: $fullscreenItem) { item in
            MediaPreviewView(item: item, onDelete: {
                fullscreenItem = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    if let current = viewModel.queue.first, current.id == item.id {
                        performSwipe(on: current, delete: true)
                    } else {
                        queueManager.enqueue([item])
                        viewModel.applyFilters()
                    }
                }
            })
        }
        .alert("Reset Swipe Progress?", isPresented: $showResetAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                viewModel.resetState(with: allMedia)
            }
        } message: {
            Text("This will reset all your swipe decisions (kept and queued) and start clean from the very beginning.")
        }
        .onAppear {
            if viewModel.queue.isEmpty {
                viewModel.loadMedia(from: allMedia)
            }
        }
        .onDisappear {
            isCommitting = false
            offset = .zero
            viewModel.commitDecisions()
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Responsive Top Navigation Bar
    private var topNavBar: some View {
        HStack(spacing: 10) {
            DarkCircleIconButton(icon: "arrow.left", accessibilityLabel: "Back") {
                dismiss()
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("Swipe Cleaner")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundColor(SwipiTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if !viewModel.queue.isEmpty {
                    Text("\(viewModel.queue.count) remaining")
                        .font(.system(size: 12, weight: .regular))
                        .monospacedDigit()
                        .tracking(-0.12)
                        .foregroundColor(SwipiTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 4)

            HStack(spacing: 8) {
                DarkCircleIconButton(
                    icon: "arrow.counterclockwise",
                    accessibilityLabel: "Reset progress"
                ) {
                    showResetAlert = true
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
                    ZStack {
                        Circle()
                            .fill(hasActiveFilter ? SwipiTheme.accentGreenTint : SwipiTheme.controlSurface)
                        Image(systemName: "line.3.horizontal.decrease")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(hasActiveFilter ? SwipiTheme.linkGreenOnDark : SwipiTheme.textPrimary)
                    }
                    .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Filter media")

                NavigationLink(destination: DeleteQueueView()) {
                    ZStack(alignment: .topTrailing) {
                        ZStack {
                            Circle()
                                .fill(queueBadgePop ? SwipiTheme.accentOrangeTint : SwipiTheme.controlSurface)
                            Image(systemName: "trash")
                                .font(.system(size: 15, weight: .regular))
                                .foregroundColor(queueBadgePop ? SwipiTheme.accentOrange : SwipiTheme.textPrimary)
                        }
                        .frame(width: 44, height: 44)

                        if totalQueueCount > 0 {
                            Text(totalQueueCount > 99 ? "99+" : "\(totalQueueCount)")
                                .font(.system(size: 10, weight: .bold))
                                .monospacedDigit()
                                .foregroundColor(.white)
                                .padding(.horizontal, 5)
                                .frame(minWidth: 18, minHeight: 18)
                                .background(Capsule().fill(vividTrashRed))
                                .scaleEffect(queueBadgePop ? 1.38 : 1.0)
                                .offset(x: 4, y: -2)
                        }
                    }
                    .animation(.spring(response: 0.28, dampingFraction: 0.55), value: queueBadgePop)
                }
                .buttonStyle(AppleScaleButtonStyle())
                .simultaneousGesture(TapGesture().onEnded {
                    viewModel.commitDecisions()
                })
                .accessibilityLabel("Open Delete Queue")
            }
        }
    }

    // MARK: - Flat Vivid Green (KEEP) & Orange-Red (TRASH) Overlay + Stamps
    private var swipeStampOverlay: some View {
        ZStack {
            if keepProgress > 0.02 {
                ZStack {
                    SwipiTheme.accentGreen
                        .opacity(Double(keepProgress) * 0.24)

                    VStack {
                        HStack {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20, weight: .bold))
                                Text("KEEP")
                                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                                    .tracking(1.4)
                            }
                            .foregroundColor(SwipiTheme.onGreenInk)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(SwipiTheme.accentGreen))
                            .rotationEffect(.degrees(-10))
                            .scaleEffect(0.75 + 0.30 * keepProgress)
                            .padding(.top, 26)
                            .padding(.leading, 20)

                            Spacer()
                        }
                        Spacer()
                    }
                }
                .opacity(Double(min(1.0, keepProgress * 1.25)))
            }

            if trashProgress > 0.02 {
                ZStack {
                    vividTrashRed
                        .opacity(Double(trashProgress) * 0.26)

                    VStack {
                        HStack {
                            Spacer()

                            HStack(spacing: 8) {
                                Image(systemName: "trash.fill")
                                    .font(.system(size: 19, weight: .bold))
                                Text("TRASH")
                                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                                    .tracking(1.4)
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(vividTrashRed))
                            .rotationEffect(.degrees(10))
                            .scaleEffect(0.75 + 0.30 * trashProgress)
                            .padding(.top, 26)
                            .padding(.trailing, 20)
                        }
                        Spacer()
                    }
                }
                .opacity(Double(min(1.0, trashProgress * 1.25)))
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Live-Reactive Bottom Action Controls
    private var controlsBar: some View {
        let keepActive = keepProgress > 0.15
        let trashActive = trashProgress > 0.15

        return HStack(spacing: 10) {
            // Keep (Left Swipe) — lights up vibrant green while swiping left
            Button(action: {
                if let item = viewModel.queue.first {
                    performSwipe(on: item, delete: false)
                }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(keepActive ? SwipiTheme.onGreenInk : SwipiTheme.accentGreen)
                    Text("Keep")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(keepActive ? SwipiTheme.onGreenInk : SwipiTheme.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    Capsule()
                        .fill(keepActive ? SwipiTheme.accentGreen : SwipiTheme.cardSurface)
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    keepActive ? SwipiTheme.accentGreen : SwipiTheme.accentGreen.opacity(0.35),
                                    lineWidth: 1.2
                                )
                        )
                )
                .scaleEffect(1.0 + keepProgress * 0.08)
                .opacity(trashActive ? 0.55 : 1.0)
            }
            .buttonStyle(AppleScaleButtonStyle())
            .animation(.easeOut(duration: 0.15), value: keepActive)

            // Undo
            Button(action: {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                    viewModel.undoLastAction()
                }
            }) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(SwipiTheme.textPrimary)
                    .frame(width: 50, height: 50)
                    .background(
                        Circle()
                            .fill(SwipiTheme.cardSurface)
                            .overlay(
                                Circle()
                                    .strokeBorder(SwipiTheme.cardBorder, lineWidth: 1)
                            )
                    )
            }
            .buttonStyle(AppleScaleButtonStyle())
            .disabled(!viewModel.canUndo)
            .opacity(viewModel.canUndo ? 1.0 : 0.35)
            .accessibilityLabel("Undo last swipe")

            // Trash (Right Swipe) — lights up vivid red/orange while swiping right
            Button(action: {
                if let item = viewModel.queue.first {
                    performSwipe(on: item, delete: true)
                }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Trash")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    Capsule()
                        .fill(trashActive ? vividTrashRed : SwipiTheme.accentOrangeFill)
                        .shadow(
                            color: trashActive ? vividTrashRed.opacity(0.55) : .clear,
                            radius: 12,
                            y: 4
                        )
                )
                .scaleEffect(1.0 + trashProgress * 0.08)
                .opacity(keepActive ? 0.55 : 1.0)
            }
            .buttonStyle(AppleScaleButtonStyle())
            .animation(.easeOut(duration: 0.15), value: trashActive)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(SwipiTheme.accentGreenTint)
                    .frame(width: 72, height: 72)
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 32, weight: .regular))
                    .foregroundColor(SwipiTheme.linkGreenOnDark)
            }

            VStack(spacing: 6) {
                Text("You're all caught up")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(SwipiTheme.textPrimary)
                Text(hasActiveFilter
                     ? "No unreviewed items match your current filter."
                     : "All items in your gallery have been reviewed.")
                    .font(.system(size: 14, weight: .regular))
                    .tracking(-0.224)
                    .foregroundColor(SwipiTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
            }

            VStack(spacing: 10) {
                if viewModel.canUndo {
                    AzurePillButton(title: "Undo Last Action", icon: "arrow.uturn.backward", tint: SwipiTheme.tileSurface) {
                        viewModel.undoLastAction()
                    }
                    .frame(width: 220)
                }

                if hasActiveFilter {
                    AzurePillButton(title: "Clear Filter", icon: "xmark") {
                        viewModel.selectedYear = nil
                        viewModel.selectedAlbum = nil
                        viewModel.applyFilters()
                    }
                    .frame(width: 220)
                } else {
                    AzurePillButton(title: "Review Again", icon: "arrow.counterclockwise") {
                        showResetAlert = true
                    }
                    .frame(width: 220)
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func performSwipe(on item: MediaItem, delete: Bool) {
        guard !isCommitting else { return }
        isCommitting = true
        UIImpactFeedbackGenerator(style: delete ? .medium : .light).impactOccurred()

        // Flash subtle green/red ambient feedback
        withAnimation(.easeOut(duration: 0.14)) {
            actionFeedbackColor = delete ? vividTrashRed : SwipiTheme.accentGreen
        }

        let duration: Double = reduceMotion ? 0.10 : 0.28
        withAnimation(.easeIn(duration: duration)) {
            offset = CGSize(width: delete ? 560 : -560, height: 24)
        }

        if delete {
            queueBadgePop = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                queueBadgePop = false
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            if delete {
                viewModel.swipeRight(on: item)
            } else {
                viewModel.swipeLeft(on: item)
            }
            offset = .zero
            isCommitting = false
            withAnimation(.easeOut(duration: 0.22)) {
                actionFeedbackColor = nil
            }
        }
    }
}

// MARK: - MediaCardView (Floating Glassmorphic Info Pill + Fullscreen Trigger)
struct MediaCardView: View, Equatable {
    static func == (lhs: MediaCardView, rhs: MediaCardView) -> Bool {
        return lhs.item.id == rhs.item.id && lhs.isActive == rhs.isActive
    }

    let item: MediaItem
    let isActive: Bool
    let onFullscreen: () -> Void
    @State private var image: UIImage? = nil
    @State private var livePhoto: PHLivePhoto? = nil
    @State private var player: AVPlayer? = nil
    @State private var isPlaying = false
    @State private var isLivePhotoPlaying = false
    @State private var playerObserver: Any? = nil

    var body: some View {
        ZStack(alignment: .bottom) {
            SwipiTheme.cardSurface

            GeometryReader { geo in
                if isActive, let livePhoto = livePhoto {
                    LivePhotoView(livePhoto: livePhoto, isPlaying: isLivePhotoPlaying)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .onTapGesture {
                            onFullscreen()
                        }
                        .onLongPressGesture(minimumDuration: 0.15) {
                        } onPressingChanged: { pressing in
                            isLivePhotoPlaying = pressing
                        }
                        .overlay(
                            Image(systemName: "livephoto")
                                .font(.system(size: 18, weight: .regular))
                                .foregroundColor(.white)
                                .padding(10)
                                .background(Circle().fill(Color.black.opacity(0.5)))
                                .padding(14),
                            alignment: .topLeading
                        )
                } else if isActive, let player = player {
                    ZStack {
                        VideoPlayer(player: player)
                            .disabled(true)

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
                                            .fill(Color.black.opacity(0.55))
                                            .frame(width: 72, height: 72)
                                        Image(systemName: "play.fill")
                                            .font(.system(size: 28))
                                            .foregroundColor(.white)
                                            .offset(x: 3)
                                    }
                                    .allowsHitTesting(false)
                                )
                        } else {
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
                        .interpolation(.medium)
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if isActive {
                                onFullscreen()
                            }
                        }
                } else {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: SwipiTheme.accentGreen))
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }

            // Top-Right Fullscreen Expand Button (44x44pt tap target)
            if isActive {
                VStack {
                    HStack {
                        Spacer()
                        Button(action: {
                            player?.pause()
                            isPlaying = false
                            onFullscreen()
                        }) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 44, height: 44)
                                .background(
                                    Circle()
                                        .fill(.ultraThinMaterial)
                                        .overlay(Circle().fill(Color.black.opacity(0.4)))
                                )
                        }
                        .buttonStyle(AppleScaleButtonStyle())
                        .accessibilityLabel("View fullscreen")
                        .padding(14)
                    }
                    Spacer()
                }
            }

            // Floating Frosted Info Pill
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(SwipiTheme.accentGreenTint)
                    Image(systemName: item.isVideo ? "film" : (item.isScreenshot ? "camera.viewfinder" : "photo"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(SwipiTheme.linkGreenOnDark)
                }
                .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.filename.isEmpty ? mediaTypeLabel : item.filename)
                        .font(.system(size: 14, weight: .semibold))
                        .tracking(-0.224)
                        .foregroundColor(.white)
                        .lineLimit(1)

                    Text("\(mediaTypeLabel) · \(item.formattedDate)")
                        .font(.system(size: 12, weight: .regular))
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
                    .overlay(
                        Capsule()
                            .fill(Color.black.opacity(0.45))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                    )
            )
            .padding(14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .onAppear {
            loadMedia()
        }
    }

    private var mediaTypeLabel: String {
        if item.isVideo {
            return "Video · \(Int(item.duration))s"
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
        if let cached = ImageCache.shared.get(item.id) {
            self.image = cached
            if isActive {
                loadActiveMedia()
            }
            return
        }

        let width = self.screenWidth
        let scale = self.screenScale

        DispatchQueue.global(qos: .userInitiated).async {
            let manager = PHImageManager.default()
            let options = PHImageRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .highQualityFormat
            options.isSynchronous = false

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
