import SwiftUI
import Photos
import UIKit

struct DeleteQueueView: View {
    @ObservedObject private var queueManager = DeleteQueueManager.shared
    @State private var isDeleting = false
    @State private var deleteErrorMessage: String? = nil
    @State private var previewItem: MediaItem? = nil
    @Environment(\.dismiss) private var dismiss

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    private var sortedQueuedItems: [MediaItem] {
        queueManager.queuedItems.sorted { $0.size > $1.size }
    }

    private var totalSizeParts: (number: String, unit: String) {
        let formatted = formatBytes(queueManager.totalSize)
        let pieces = formatted.split(separator: " ", maxSplits: 1)
        if pieces.count == 2 {
            return (String(pieces[0]), String(pieces[1]))
        }
        return (formatted, "")
    }

    var body: some View {
        ZStack {
            SwipiTheme.canvas.ignoresSafeArea()

            VStack(spacing: 0) {
                topNavBar
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                if queueManager.queuedItems.isEmpty {
                    emptyStateView
                } else {
                    // Big Bold Flat MB Header
                    VStack(alignment: .leading, spacing: 4) {
                        let parts = totalSizeParts
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(parts.number)
                                .font(.system(size: 52, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .tracking(-1.0)
                                .foregroundColor(SwipiTheme.textPrimary)

                            Text(parts.unit)
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundColor(SwipiTheme.accentOrange)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                        Text("\(queueManager.queuedItems.count) items ready to free up · Tap any photo to zoom")
                            .font(.system(size: 13, weight: .regular))
                            .monospacedDigit()
                            .foregroundColor(SwipiTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)

                    if let errorMsg = deleteErrorMessage {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(SwipiTheme.accentOrange)
                            Text(errorMsg)
                                .font(.system(size: 13, weight: .regular))
                                .foregroundColor(SwipiTheme.accentOrange)
                            Spacer()
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 12)
                    }

                    // 2-Column Clear Zoomable Photo Grid
                    ScrollView(showsIndicators: false) {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(sortedQueuedItems) { item in
                                QueueGridCell(
                                    item: item,
                                    onTapPreview: {
                                        previewItem = item
                                    },
                                    onKeep: {
                                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                            queueManager.dequeue([item])
                                        }
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 20)
                    }
                    .safeAreaInset(edge: .bottom) {
                        bottomActionPanel
                    }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(item: $previewItem) { item in
            MediaPreviewView(
                item: item,
                actionTitle: "Restore (Keep Photo)",
                actionIcon: "checkmark.circle.fill",
                actionTint: SwipiTheme.accentGreen,
                onDelete: {
                    withAnimation {
                        queueManager.dequeue([item])
                    }
                    previewItem = nil
                }
            )
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Top Navigation Bar
    private var topNavBar: some View {
        HStack {
            DarkCircleIconButton(icon: "arrow.left", accessibilityLabel: "Back") {
                dismiss()
            }

            Spacer()

            Text("Delete Queue")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundColor(SwipiTheme.textPrimary)

            Spacer()

            if !queueManager.queuedItems.isEmpty {
                Button(action: {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation {
                        queueManager.clearQueue()
                        deleteErrorMessage = nil
                    }
                }) {
                    Text("Clear")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(SwipiTheme.accentGreen)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                }
                .buttonStyle(AppleScaleButtonStyle())
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
    }

    // MARK: - Empty State
    private var emptyStateView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Spacer()

            Image(systemName: "tray")
                .font(.system(size: 38, weight: .light))
                .foregroundColor(SwipiTheme.textSecondary)

            Text("Queue is empty")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(SwipiTheme.textPrimary)
                .padding(.top, 6)

            Text("Swipe right on photos or select items from any category to stage them for deletion.")
                .font(.system(size: 16, weight: .regular))
                .lineSpacing(4)
                .foregroundColor(SwipiTheme.textSecondary)

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
    }

    // MARK: - Bottom Sticky Action Bar (Extends cleanly through bottom safe area)
    private var bottomActionPanel: some View {
        VStack(spacing: 0) {
            AzurePillButton(
                title: "Delete \(queueManager.queuedItems.count) Items (\(formatBytes(queueManager.totalSize)))",
                icon: "trash.fill",
                tint: SwipiTheme.accentOrangeFill,
                isLoading: isDeleting
            ) {
                deleteItems()
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 12)
        }
        .background(
            SwipiTheme.bandAlt
                .ignoresSafeArea(edges: .bottom)
                .overlay(
                    Rectangle()
                        .fill(SwipiTheme.hairline)
                        .frame(height: 0.5),
                    alignment: .top
                )
        )
    }

    private func deleteItems() {
        isDeleting = true
        deleteErrorMessage = nil
        let queued = Array(queueManager.queuedItems)
        let assets = queued.map { $0.asset }
        let deletedIDs = Set(queued.map(\.id))

        PhotoManager.shared.deleteAssets(assets) { success, error in
            DispatchQueue.main.async {
                isDeleting = false
                if success {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    queueManager.markPermanentlyDeleted(deletedIDs)
                    dismiss()
                } else {
                    deleteErrorMessage = error?.localizedDescription ?? "Deletion was cancelled."
                }
            }
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 MB" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

// MARK: - Large 2-Column Queue Photo Grid Cell (Pixel-Exact Hit-Testing)
private struct QueueGridCell: View {
    let item: MediaItem
    let onTapPreview: () -> Void
    let onKeep: () -> Void

    var body: some View {
        Color.clear
            .aspectRatio(0.92, contentMode: .fit)
            .overlay(
                ZStack {
                    CachedAssetThumbnail(item: item, targetPixelSize: 400)

                    // Bottom legibility scrim for bold MB label
                    VStack {
                        Spacer()
                        LinearGradient(
                            colors: [Color.black.opacity(0.78), Color.clear],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                        .frame(height: 64)
                    }
                    .allowsHitTesting(false)

                    // Video badge (top-left) + bottom-left MB readout + expand cue
                    VStack {
                        HStack {
                            if item.isVideo {
                                HStack(spacing: 4) {
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 9, weight: .bold))
                                    Text("\(Int(item.duration))s")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .monospacedDigit()
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Color.black.opacity(0.68)))
                            }
                            Spacer()
                        }
                        .padding(8)

                        Spacer()

                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.sizeString)
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundColor(.white)

                                Text(item.isVideo ? "Video" : (item.isScreenshot ? "Screenshot" : "Photo"))
                                    .font(.system(size: 11, weight: .regular))
                                    .foregroundColor(.white.opacity(0.75))
                            }

                            Spacer()

                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white.opacity(0.85))
                                .padding(6)
                                .background(Circle().fill(Color.black.opacity(0.55)))
                        }
                        .padding(10)
                    }
                    .allowsHitTesting(false)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .onTapGesture {
                onTapPreview()
            }
            .overlay(alignment: .topTrailing) {
                Button(action: onKeep) {
                    Text("Keep")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(SwipiTheme.onGreenInk)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(SwipiTheme.accentGreen))
                }
                .buttonStyle(AppleScaleButtonStyle())
                .accessibilityLabel("Keep item")
                .padding(8)
            }
    }
}
