import SwiftUI
import Photos
import UIKit

enum HomeCategoryRoute: Hashable, Identifiable {
    case largest
    case videos
    case whatsapp
    case screenshots

    var id: Self { self }

    var title: String {
        switch self {
        case .largest: return "Largest Files"
        case .videos: return "All Videos"
        case .whatsapp: return "WA Cleaner"
        case .screenshots: return "Screenshots"
        }
    }

    var filter: MediaFilter {
        switch self {
        case .largest: return .largestFiles
        case .videos: return .largeVideos
        case .whatsapp: return .whatsapp
        case .screenshots: return .screenshots
        }
    }
}

struct DashboardView: View {
    @StateObject private var viewModel = DashboardViewModel()
    @ObservedObject private var queueManager = DeleteQueueManager.shared
    @State private var hasPermission = false
    @State private var permissionDenied = false

    @State private var openSwipeCleaner = false
    @State private var openDeleteQueue = false
    @State private var selectedCategory: HomeCategoryRoute? = nil

    private var mediaReady: Bool { viewModel.totalItemCount > 0 || !viewModel.allMedia.isEmpty }

    private var totalSizeParts: (number: String, unit: String) {
        let formatted = viewModel.totalSizeFormatted
        let pieces = formatted.split(separator: " ", maxSplits: 1)
        if pieces.count == 2 {
            return (String(pieces[0]), String(pieces[1]))
        }
        return (formatted, "")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                SwipiTheme.canvas.ignoresSafeArea()

                if hasPermission {
                    if viewModel.isLoading {
                        SwipiLoadingDeckView()
                    } else {
                        nonScrollingHomeView
                    }
                } else {
                    permissionView
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $openSwipeCleaner) {
                SwipeCleanerView(allMedia: viewModel.allMedia)
            }
            .navigationDestination(isPresented: $openDeleteQueue) {
                DeleteQueueView()
            }
            .navigationDestination(item: $selectedCategory) { route in
                MediaListView(
                    viewModel: MediaListViewModel(filterType: route.filter, allMedia: viewModel.allMedia),
                    title: route.title
                )
            }
            .onAppear {
                checkPermission()
            }
        }
        .tint(SwipiTheme.accentGreen)
        .preferredColorScheme(.dark)
    }

    // MARK: - Flat Top Brand Header
    private var topBrandHeader: some View {
        HStack(alignment: .center) {
            Text("Swipi")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundColor(SwipiTheme.textPrimary)

            Spacer()

            HStack(spacing: 10) {
                DarkCircleIconButton(
                    icon: "arrow.clockwise",
                    accessibilityLabel: "Refresh gallery stats"
                ) {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    viewModel.analyzeGallery(force: true)
                }

                DarkCircleIconButton(
                    icon: "trash",
                    accessibilityLabel: "Open Delete Queue",
                    badgeCount: queueManager.queuedItems.count
                ) {
                    openDeleteQueue = true
                }
            }
        }
    }

    // MARK: - Flat, Bold Single-Screen Home (Ronas IT Inspired Color Blocking)
    private var nonScrollingHomeView: some View {
        VStack(spacing: 0) {
            topBrandHeader
                .padding(.horizontal, 20)
                .padding(.top, 8)

            // 1. Flat Crisp Storage Hero (8dp spacing rhythm, balanced right-aligned queue pill)
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 8) {
                    Text("TOTAL STORAGE")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundColor(SwipiTheme.textSecondary)

                    if viewModel.isLoadingSizes {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: SwipiTheme.accentGreen))
                            .scaleEffect(0.65)
                        Text("Scanning…")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(SwipiTheme.textMuted)
                    }

                    Spacer()

                    if !queueManager.queuedItems.isEmpty {
                        Button(action: { openDeleteQueue = true }) {
                            HStack(spacing: 4) {
                                Text("\(DashboardViewModel.formatBytes(queueManager.totalSize)) queued")
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .bold))
                            }
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(SwipiTheme.accentOrangeFill))
                        }
                        .buttonStyle(AppleScaleButtonStyle())
                    }
                }

                if viewModel.totalSize > 0 {
                    let parts = totalSizeParts
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(parts.number)
                            .font(.system(size: 52, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .tracking(-1.0)
                            .foregroundColor(SwipiTheme.textPrimary)

                        Text(parts.unit)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundColor(SwipiTheme.accentGreen)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(viewModel.totalItemCount.formatted(.number))
                            .font(.system(size: 52, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .tracking(-1.0)
                            .foregroundColor(SwipiTheme.textPrimary)

                        Text("items")
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .foregroundColor(SwipiTheme.accentGreen)
                    }
                }

                // Flat Solid Proportional Bar + Inline Counts
                VStack(alignment: .leading, spacing: 8) {
                    storageProportionBar

                    HStack(spacing: 14) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(SwipiTheme.accentGreen)
                                .frame(width: 7, height: 7)
                            Text("\(viewModel.totalPhotos.formatted(.number)) Photos")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(SwipiTheme.textSecondary)
                        }

                        HStack(spacing: 6) {
                            Circle()
                                .fill(SwipiTheme.accentOrange)
                                .frame(width: 7, height: 7)
                            Text("\(viewModel.totalVideos.formatted(.number)) Videos")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(SwipiTheme.textSecondary)
                        }

                        Spacer()

                        Text("\(viewModel.totalItemCount.formatted(.number)) total")
                            .font(.system(size: 12, weight: .regular))
                            .monospacedDigit()
                            .foregroundColor(SwipiTheme.textMuted)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            // 2. Flat Color-Blocked 2x2 Menu Cards (Consistent 12pt grid rhythm + balanced heights)
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    // Solid Vibrant Orange Card
                    FlatMenuCard(
                        title: "Largest Files",
                        metric: viewModel.totalSize > 0 ? viewModel.totalSizeFormatted : viewModel.totalItemCount.formatted(.number),
                        subtitle: viewModel.isLoadingSizes ? "Calculating…" : "Biggest space first",
                        icon: "arrow.down.circle.fill",
                        surfaceColor: SwipiTheme.accentOrange,
                        titleColor: .white,
                        subtitleColor: Color.white.opacity(0.84),
                        iconBadgeBg: Color.white.opacity(0.22),
                        iconColor: .white,
                        arrowColor: Color.white.opacity(0.85),
                        isDisabled: !mediaReady || viewModel.isLoadingSizes
                    ) {
                        selectedCategory = .largest
                    }

                    // Solid Matte Charcoal Card (Orange Accent Badge)
                    FlatMenuCard(
                        title: "All Videos",
                        metric: viewModel.videosSize > 0
                            ? DashboardViewModel.formatBytes(viewModel.videosSize)
                            : viewModel.totalVideos.formatted(.number),
                        subtitle: "\(viewModel.totalVideos.formatted(.number)) clips",
                        icon: "play.fill",
                        surfaceColor: SwipiTheme.cardSurface,
                        titleColor: SwipiTheme.textPrimary,
                        subtitleColor: SwipiTheme.textMuted,
                        iconBadgeBg: SwipiTheme.accentOrange,
                        iconColor: .white,
                        arrowColor: SwipiTheme.textMuted,
                        isDisabled: !mediaReady || viewModel.isLoadingSizes
                    ) {
                        selectedCategory = .videos
                    }
                }

                HStack(spacing: 12) {
                    // Solid Matte Charcoal Card (Lime Green Accent Badge)
                    FlatMenuCard(
                        title: "WA Cleaner",
                        metric: viewModel.whatsappSize > 0
                            ? DashboardViewModel.formatBytes(viewModel.whatsappSize)
                            : viewModel.totalWhatsApp.formatted(.number),
                        subtitle: "\(viewModel.totalWhatsApp.formatted(.number)) chat files",
                        icon: "message.fill",
                        surfaceColor: SwipiTheme.cardSurface,
                        titleColor: SwipiTheme.textPrimary,
                        subtitleColor: SwipiTheme.textMuted,
                        iconBadgeBg: SwipiTheme.accentGreen,
                        iconColor: SwipiTheme.onGreenInk,
                        arrowColor: SwipiTheme.textMuted,
                        isDisabled: !mediaReady
                    ) {
                        selectedCategory = .whatsapp
                    }

                    // Solid Vibrant Lime-Green Card
                    FlatMenuCard(
                        title: "Screenshots",
                        metric: viewModel.screenshotsSize > 0
                            ? DashboardViewModel.formatBytes(viewModel.screenshotsSize)
                            : viewModel.totalScreenshots.formatted(.number),
                        subtitle: "\(viewModel.totalScreenshots.formatted(.number)) captures",
                        icon: "camera.viewfinder",
                        surfaceColor: SwipiTheme.accentGreen,
                        titleColor: SwipiTheme.onGreenInk,
                        subtitleColor: SwipiTheme.onGreenInk.opacity(0.74),
                        iconBadgeBg: SwipiTheme.onGreenInk.opacity(0.14),
                        iconColor: SwipiTheme.onGreenInk,
                        arrowColor: SwipiTheme.onGreenInk.opacity(0.75),
                        isDisabled: !mediaReady
                    ) {
                        selectedCategory = .screenshots
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)

            Spacer(minLength: 12)

            // 3. Flat Prominent Bottom Swipi Logo Card Launcher
            BottomPeekSwipeLauncher(isEnabled: mediaReady) {
                openSwipeCleaner = true
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var storageProportionBar: some View {
        let useBytes = viewModel.totalSize > 0
        let p = Double(useBytes ? viewModel.photosSize : Int64(viewModel.totalPhotos))
        let v = Double(useBytes ? viewModel.videosSize : Int64(viewModel.totalVideos))
        let s = Double(useBytes ? viewModel.screenshotsSize : Int64(viewModel.totalScreenshots))
        let total = max(p + v + s, 1)

        return GeometryReader { geo in
            let w = max(geo.size.width - 4, 0)
            HStack(spacing: 3) {
                if p > 0 {
                    Capsule()
                        .fill(SwipiTheme.accentGreen)
                        .frame(width: max(6, w * (p / total)))
                }
                if v > 0 {
                    Capsule()
                        .fill(SwipiTheme.accentOrange)
                        .frame(width: max(6, w * (v / total)))
                }
                if s > 0 {
                    Capsule()
                        .fill(Color.white.opacity(0.35))
                        .frame(width: max(6, w * (s / total)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Capsule().fill(SwipiTheme.tileSurface))
            .clipShape(Capsule())
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    // MARK: - Permission View
    private var permissionView: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()

            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(SwipiTheme.accentGreen)
                    .frame(width: 60, height: 60)
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundColor(SwipiTheme.onGreenInk)
            }

            Text(permissionDenied ? "Photo Access Disabled" : "Photo Access Required")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundColor(SwipiTheme.textPrimary)
                .padding(.top, 20)

            Text(permissionDenied
                 ? "Enable photo library access in Settings so Swipi can analyze storage and help you clean up large files."
                 : "Swipi needs access to your photo library to analyze storage usage and let you swipe through photos and videos.")
                .font(.system(size: 16, weight: .regular))
                .lineSpacing(5)
                .foregroundColor(SwipiTheme.textSecondary)
                .padding(.top, 10)

            AzurePillButton(
                title: permissionDenied ? "Open Settings" : "Grant Access"
            ) {
                if permissionDenied, let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                } else {
                    PhotoManager.shared.requestPermission { granted in
                        self.hasPermission = granted
                        self.permissionDenied = !granted
                        if granted {
                            viewModel.analyzeGallery()
                        }
                    }
                }
            }
            .padding(.top, 28)

            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private func checkPermission() {
        let status = PhotoManager.shared.authorizationStatus
        if status == .authorized || status == .limited {
            hasPermission = true
            permissionDenied = false
            viewModel.analyzeGallery()
        } else if status == .denied || status == .restricted {
            permissionDenied = true
        }
    }
}

// MARK: - Flat Solid Color-Blocked Menu Card (Zero Gradients, Zero Glows)
private struct FlatMenuCard: View {
    let title: String
    let metric: String
    let subtitle: String
    let icon: String
    let surfaceColor: Color
    let titleColor: Color
    let subtitleColor: Color
    let iconBadgeBg: Color
    let iconColor: Color
    let arrowColor: Color
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        }) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    ZStack {
                        Circle()
                            .fill(iconBadgeBg)
                            .frame(width: 38, height: 38)
                        Image(systemName: icon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(iconColor)
                    }

                    Spacer()

                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(arrowColor)
                }

                Spacer(minLength: 14)

                VStack(alignment: .leading, spacing: 3) {
                    Text(metric)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .tracking(-0.4)
                        .foregroundColor(titleColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text(title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(titleColor)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular))
                        .monospacedDigit()
                        .foregroundColor(subtitleColor)
                        .lineLimit(1)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 132, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(surfaceColor)
            )
        }
        .buttonStyle(AppleScaleButtonStyle(pressedScale: 0.96))
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.45 : 1.0)
    }
}
