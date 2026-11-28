import SwiftUI
import UIKit

// MARK: - Swipi Brand Colors for Logo Cards
private enum SwipiLogoPalette {
    static let greenTop = Color(red: 132/255, green: 248/255, blue: 96/255)      // #84F860
    static let greenBottom = Color(red: 76/255, green: 214/255, blue: 74/255)    // #4CD64A
    static let orangeTop = Color(red: 244/255, green: 92/255, blue: 48/255)      // #F45C30
    static let orangeBottom = Color(red: 186/255, green: 38/255, blue: 26/255)   // #BA261A
    static let broomInk = Color(red: 15/255, green: 19/255, blue: 36/255)        // #0F1324
}

// MARK: - Swipi Broom Vector Silhouette (Matches App Icon)
struct SwipiBroomGlyph: View {
    var size: CGFloat = 104
    var color: Color = SwipiLogoPalette.broomInk
    var baseRotation: Double = 26

    var body: some View {
        Canvas { context, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height

            context.translateBy(x: w * 0.5, y: h * 0.5)
            context.rotate(by: .degrees(baseRotation))
            context.translateBy(x: -w * 0.5, y: -h * 0.5)

            // Handle
            let handleRect = CGRect(
                x: w * 0.43,
                y: h * 0.08,
                width: w * 0.14,
                height: h * 0.34
            )
            let handlePath = Path(roundedRect: handleRect, cornerRadius: w * 0.07)
            context.fill(handlePath, with: .color(color))

            // Collar
            var collarPath = Path()
            collarPath.addRoundedRect(
                in: CGRect(x: w * 0.30, y: h * 0.38, width: w * 0.40, height: h * 0.13),
                cornerSize: CGSize(width: w * 0.09, height: w * 0.09)
            )
            context.fill(collarPath, with: .color(color))

            // Bristles (swept fan with split notch matching Swipi icon)
            var leftBristle = Path()
            leftBristle.move(to: CGPoint(x: w * 0.30, y: h * 0.55))
            leftBristle.addLine(to: CGPoint(x: w * 0.54, y: h * 0.55))
            leftBristle.addQuadCurve(
                to: CGPoint(x: w * 0.42, y: h * 0.92),
                control: CGPoint(x: w * 0.50, y: h * 0.76)
            )
            leftBristle.addQuadCurve(
                to: CGPoint(x: w * 0.14, y: h * 0.85),
                control: CGPoint(x: w * 0.26, y: h * 0.92)
            )
            leftBristle.addQuadCurve(
                to: CGPoint(x: w * 0.30, y: h * 0.55),
                control: CGPoint(x: w * 0.25, y: h * 0.72)
            )
            leftBristle.closeSubpath()
            context.fill(leftBristle, with: .color(color))

            var rightBristle = Path()
            rightBristle.move(to: CGPoint(x: w * 0.57, y: h * 0.55))
            rightBristle.addLine(to: CGPoint(x: w * 0.70, y: h * 0.55))
            rightBristle.addQuadCurve(
                to: CGPoint(x: w * 0.78, y: h * 0.88),
                control: CGPoint(x: w * 0.77, y: h * 0.73)
            )
            rightBristle.addQuadCurve(
                to: CGPoint(x: w * 0.50, y: h * 0.93),
                control: CGPoint(x: w * 0.66, y: h * 0.94)
            )
            rightBristle.addQuadCurve(
                to: CGPoint(x: w * 0.57, y: h * 0.55),
                control: CGPoint(x: w * 0.58, y: h * 0.74)
            )
            rightBristle.closeSubpath()
            context.fill(rightBristle, with: .color(color))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Optically-Kerned Curved Arc Text (Zero Character Collisions)
struct CurvedArcText: View {
    let text: String
    var radius: CGFloat = 290
    var fontSize: CGFloat = 22
    var tracking: CGFloat = 1.2
    var color: Color = .white

    private var glyphPlacements: [(char: String, angleRadians: Double)] {
        let descriptor = UIFont.systemFont(ofSize: fontSize, weight: .semibold)
            .fontDescriptor
            .withDesign(.rounded)
        let uiFont = descriptor.map { UIFont(descriptor: $0, size: fontSize) }
            ?? UIFont.systemFont(ofSize: fontSize, weight: .semibold)
        let attrs: [NSAttributedString.Key: Any] = [.font: uiFont]

        let chars = text.map { String($0) }
        let widths: [CGFloat] = chars.map { char in
            let w = (char as NSString).size(withAttributes: attrs).width
            return w + tracking
        }
        let totalWidth = widths.reduce(0, +) - (chars.isEmpty ? 0 : tracking)

        var cursor: CGFloat = 0
        var result: [(String, Double)] = []
        for (idx, char) in chars.enumerated() {
            let w = widths[idx]
            let centerOffset = (cursor + (w - tracking) / 2.0) - (totalWidth / 2.0)
            let angleRad = Double(centerOffset / radius)
            result.append((char, angleRad))
            cursor += w
        }
        return result
    }

    var body: some View {
        ZStack {
            ForEach(Array(glyphPlacements.enumerated()), id: \.offset) { _, item in
                Text(item.char)
                    .font(.system(size: fontSize, weight: .semibold, design: .rounded))
                    .foregroundColor(color)
                    .offset(y: -radius)
                    .rotationEffect(.radians(item.angleRadians))
                    .offset(y: radius)
            }
        }
        .frame(height: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

// MARK: - Animated Sweeping Broom Loader (Pure GPU Transform, Zero Layout Thrashing)
struct SwipiLoadingDeckView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSweepingRight = false

    var body: some View {
        VStack(spacing: 24) {
            ZStack(alignment: .bottom) {
                // Flat subtle floor surface line
                Capsule()
                    .fill(SwipiTheme.tileSurface)
                    .frame(width: 112, height: 4)
                    .offset(y: -4)

                // Subtle flat dust motes kicked up alternating left and right
                Circle()
                    .fill(SwipiTheme.accentOrange)
                    .frame(width: 7, height: 7)
                    .offset(
                        x: isSweepingRight ? 46 : 24,
                        y: isSweepingRight ? -20 : -8
                    )
                    .scaleEffect(isSweepingRight ? 1.0 : 0.35)
                    .opacity(isSweepingRight ? 0.95 : 0.0)

                Circle()
                    .fill(SwipiTheme.accentGreen.opacity(0.85))
                    .frame(width: 5, height: 5)
                    .offset(
                        x: isSweepingRight ? 34 : 18,
                        y: isSweepingRight ? -10 : -5
                    )
                    .scaleEffect(isSweepingRight ? 0.9 : 0.3)
                    .opacity(isSweepingRight ? 0.75 : 0.0)

                Circle()
                    .fill(SwipiTheme.accentOrange)
                    .frame(width: 7, height: 7)
                    .offset(
                        x: isSweepingRight ? -24 : -46,
                        y: isSweepingRight ? -8 : -20
                    )
                    .scaleEffect(isSweepingRight ? 0.35 : 1.0)
                    .opacity(isSweepingRight ? 0.0 : 0.95)

                Circle()
                    .fill(SwipiTheme.accentGreen.opacity(0.85))
                    .frame(width: 5, height: 5)
                    .offset(
                        x: isSweepingRight ? -18 : -34,
                        y: isSweepingRight ? -5 : -10
                    )
                    .scaleEffect(isSweepingRight ? 0.3 : 0.9)
                    .opacity(isSweepingRight ? 0.0 : 0.75)

                // Flat Lime-Green Swipi Broom sweeping back and forth from the handle pivot
                SwipiBroomGlyph(
                    size: 92,
                    color: SwipiTheme.accentGreen,
                    baseRotation: 0
                )
                .rotationEffect(
                    .degrees(reduceMotion ? 14 : (isSweepingRight ? -22 : 22)),
                    anchor: UnitPoint(x: 0.5, y: 0.14)
                )
                .offset(
                    x: reduceMotion ? 0 : (isSweepingRight ? 12 : -12),
                    y: -8
                )
            }
            .frame(width: 150, height: 112)
            .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text("Preparing Your Library")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(SwipiTheme.textPrimary)

                Text("Sweeping through your photos & videos…")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(SwipiTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.62).repeatForever(autoreverses: true)) {
                isSweepingRight = true
            }
        }
    }
}

// MARK: - Prominent Bottom Swipi Card Launcher (Pull Up Toward Center or Tap to Enter Swipe Mode)
struct BottomPeekSwipeLauncher: View {
    let isEnabled: Bool
    let onLaunch: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragY: CGFloat = 0
    @State private var dragX: CGFloat = 0
    @State private var hasReachedThreshold = false

    private let launchThreshold: CGFloat = 88

    private var pullProgress: CGFloat {
        min(1.0, max(0.0, -dragY / launchThreshold))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Clean flat dim veil while pulling card up toward center
            if pullProgress > 0.02 {
                Color.black
                    .opacity(Double(pullProgress) * 0.52)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            VStack(spacing: 4) {
                // Subtle upward pull cue
                HStack(spacing: 4) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 10, weight: .semibold))
                    Text(hasReachedThreshold ? "Release to start" : "Pull up or tap")
                        .font(.system(size: 12, weight: .regular))
                        .tracking(-0.12)
                }
                .foregroundColor(hasReachedThreshold ? SwipiTheme.accentGreen : SwipiTheme.textMuted)
                .offset(y: dragY * 0.25)

                // Optically-kerned curved "Let's Swipe" arc
                CurvedArcText(
                    text: hasReachedThreshold ? "Release Now" : "Let's Swipe",
                    radius: 280,
                    fontSize: 22,
                    tracking: 1.4,
                    color: hasReachedThreshold ? SwipiTheme.accentGreen : .white
                )
                .offset(y: dragY * 0.35)

                // Flat Solid Overlapping Orange & Lime-Green Swipi Logo Cards (Centered Visual Mass)
                ZStack {
                    // Back solid flat coral-orange card
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(SwipiTheme.accentOrange)
                        .frame(width: 192, height: 192)
                        .rotationEffect(.degrees(-14 + Double(pullProgress) * 8))
                        .offset(
                            x: -44 + dragX * 0.25 + pullProgress * 16,
                            y: 26 + dragY * 0.65
                        )
                        .scaleEffect(1.0 + pullProgress * 0.08)

                    // Front solid flat lime-green card with crisp Swipi broom emblem
                    ZStack {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(SwipiTheme.accentGreen)

                        SwipiBroomGlyph(size: 108)
                            .offset(x: 4, y: -8)
                    }
                    .frame(width: 212, height: 212)
                    .rotationEffect(.degrees(7 - Double(pullProgress) * 7))
                    .offset(
                        x: 16 + dragX * 0.55 - pullProgress * 16,
                        y: 12 + dragY * 0.92
                    )
                    .scaleEffect(1.0 + pullProgress * 0.14)
                }
                .frame(width: 296, height: 184, alignment: .top)
            }
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        guard isEnabled else { return }
                        dragY = value.translation.height < 0
                            ? value.translation.height
                            : value.translation.height * 0.16
                        dragX = value.translation.width * 0.35

                        let reached = -value.translation.height >= launchThreshold
                        if reached != hasReachedThreshold {
                            hasReachedThreshold = reached
                            UIImpactFeedbackGenerator(style: reached ? .medium : .light).impactOccurred()
                        }
                    }
                    .onEnded { value in
                        guard isEnabled else {
                            resetDrag()
                            return
                        }
                        if -value.translation.height >= launchThreshold {
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                            resetDrag()
                            onLaunch()
                        } else {
                            resetDrag()
                        }
                    }
            )
            .onTapGesture {
                guard isEnabled else { return }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onLaunch()
            }
            .opacity(isEnabled ? 1.0 : 0.45)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Let's Swipe")
            .accessibilityHint("Pull the Swipi card up toward the center or tap to start Swipe Cleaner")
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private func resetDrag() {
        hasReachedThreshold = false
        if reduceMotion {
            dragY = 0
            dragX = 0
        } else {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.74)) {
                dragY = 0
                dragX = 0
            }
        }
    }
}
