import SwiftUI
import Photos

// MARK: - Swipi Flat Design System
// Crisp flat obsidian surfaces with solid Swipi Lime-Green & Vibrant Orange
// color-blocked accents — zero decorative gradients, zero neon glows.
enum SwipiTheme {
    // Flat Dark Surfaces
    static let canvas = Color(red: 13/255, green: 14/255, blue: 16/255)          // #0D0E10
    static let bandAlt = Color(red: 22/255, green: 24/255, blue: 28/255)         // #16181C
    static let cardSurface = Color(red: 28/255, green: 30/255, blue: 34/255)     // #1C1E22
    static let tileSurface = Color(red: 36/255, green: 39/255, blue: 44/255)     // #24272C
    static let controlSurface = Color(red: 28/255, green: 30/255, blue: 34/255)  // #1C1E22
    static let cardBorder = Color.white.opacity(0.06)
    static let hairline = Color.white.opacity(0.08)

    // Flat Ink
    static let textPrimary = Color.white
    static let textSecondary = Color(red: 168/255, green: 173/255, blue: 184/255)
    static let textMuted = Color(red: 126/255, green: 132/255, blue: 144/255)

    // Swipi Flat Brand Lime-Green (Ronas IT / Swipi Icon Front Card)
    static let accentGreen = Color(red: 155/255, green: 229/255, blue: 90/255)   // #9BE55A
    static let linkGreenOnDark = Color(red: 155/255, green: 229/255, blue: 90/255)
    static let accentGreenTint = Color(red: 26/255, green: 44/255, blue: 24/255)
    static let onGreenInk = Color(red: 17/255, green: 18/255, blue: 20/255)      // #111214 (WCAG AAA on lime)

    // Swipi Flat Brand Vibrant Orange (Ronas IT / Swipi Icon Back Card)
    static let accentOrange = Color(red: 255/255, green: 90/255, blue: 31/255)   // #FF5A1F
    static let accentOrangeFill = Color(red: 235/255, green: 74/255, blue: 28/255)// #EB4A1C (WCAG AA with white)
    static let accentOrangeTint = Color(red: 52/255, green: 24/255, blue: 16/255)

    // Semantic Aliases
    static let accentBlue = accentGreen
    static let linkBlueOnDark = linkGreenOnDark
    static let accentBlueTint = accentGreenTint
    static let keepGreen = accentGreen
    static let dangerRed = accentOrangeFill

    // Border Radius Scale
    static let radiusSm: CGFloat = 8
    static let radiusMd: CGFloat = 12
    static let radiusLg: CGFloat = 22
}

// MARK: - Active Press Micro-Interaction (transform: scale(0.95))
struct AppleScaleButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.95

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Flat Circular Control Button (44x44)
struct DarkCircleIconButton: View {
    let icon: String
    let accessibilityLabel: String
    var badgeCount: Int = 0
    var isActive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    Circle()
                        .fill(isActive ? SwipiTheme.accentGreen : SwipiTheme.controlSurface)
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(isActive ? SwipiTheme.onGreenInk : SwipiTheme.textPrimary)
                }
                .frame(width: 44, height: 44)

                if badgeCount > 0 {
                    Text(badgeCount > 99 ? "99+" : "\(badgeCount)")
                        .font(.system(size: 10, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(.white)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(Capsule().fill(SwipiTheme.accentOrangeFill))
                        .offset(x: 2, y: -2)
                }
            }
        }
        .buttonStyle(AppleScaleButtonStyle())
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - Flat Primary Action Pill Button
struct AzurePillButton: View {
    let title: String
    var icon: String? = nil
    var tint: Color = SwipiTheme.accentGreen
    var foregroundColor: Color? = nil
    var isLoading: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void

    private var resolvedForeground: Color {
        if let custom = foregroundColor { return custom }
        return tint == SwipiTheme.accentGreen ? SwipiTheme.onGreenInk : .white
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: resolvedForeground))
                } else {
                    if let icon = icon {
                        Image(systemName: icon)
                            .font(.system(size: 15, weight: .semibold))
                    }
                    Text(title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                }
            }
            .foregroundColor(resolvedForeground)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(Capsule().fill(tint))
            .opacity(isDisabled ? 0.45 : 1.0)
        }
        .buttonStyle(AppleScaleButtonStyle())
        .disabled(isDisabled || isLoading)
    }
}

// MARK: - Lightweight Cached Media Thumbnail (Strict Clipped Bounds, Non-Bleeding Hit-Test)
struct CachedAssetThumbnail: View {
    let item: MediaItem
    var targetPixelSize: CGFloat = 320
    @State private var image: UIImage? = nil
    @State private var requestID: PHImageRequestID? = nil

    var body: some View {
        GeometryReader { geo in
            ZStack {
                SwipiTheme.tileSurface

                if let img = image {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .allowsHitTesting(false)
        .onAppear {
            loadThumbnail()
        }
        .onChange(of: item.id) { _, _ in
            cancelRequest()
            image = nil
            loadThumbnail()
        }
        .onDisappear {
            cancelRequest()
        }
    }

    private func cancelRequest() {
        if let id = requestID {
            PHImageManager.default().cancelImageRequest(id)
            requestID = nil
        }
    }

    private func loadThumbnail() {
        let requestedID = item.id
        if let cached = ImageCache.shared.get(requestedID) {
            self.image = cached
            return
        }
        let manager = PHImageManager.default()
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .opportunistic

        self.requestID = manager.requestImage(
            for: item.asset,
            targetSize: CGSize(width: targetPixelSize, height: targetPixelSize),
            contentMode: .aspectFill,
            options: options
        ) { result, _ in
            if let result = result {
                ImageCache.shared.set(requestedID, image: result)
                DispatchQueue.main.async {
                    if self.item.id == requestedID {
                        self.image = result
                    }
                    self.requestID = nil
                }
            }
        }
    }
}
