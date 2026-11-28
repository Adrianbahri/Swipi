import SwiftUI
import Photos
import PhotosUI
import UIKit

struct CellFramePreference: PreferenceKey {
    typealias Value = [String: CGRect]
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

struct SkeletonCell: View {
    var body: some View {
        Rectangle()
            .fill(SwipiTheme.bandAlt)
            .aspectRatio(1, contentMode: .fill)
    }
}

struct MediaListView: View {
    @StateObject var viewModel: MediaListViewModel
    @ObservedObject private var queueManager = DeleteQueueManager.shared
    @Environment(\.dismiss) private var dismiss
    let title: String
    var isEmbedded: Bool = false

    @State private var isSelectMode = false
    @State private var previewItem: MediaItem? = nil
    @State private var cellFrames: [String: CGRect] = [:]
    @State private var dragStartItemID: String? = nil
    @State private var initiallySelectedItems: Set<MediaItem> = []

    // Exact 3-column Apple Photos square grid — consistent across iPhone SE, iPhone 17, and Pro Max
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)

    var body: some View {
        ZStack {
            SwipiTheme.canvas.ignoresSafeArea()

            VStack(spacing: 0) {
                topNavBar
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                if viewModel.isLoading {
                    ScrollView(showsIndicators: false) {
                        LazyVGrid(columns: columns, spacing: 2) {
                            ForEach(0..<18, id: \.self) { _ in
                                SkeletonCell()
                            }
                        }
                    }
                } else if viewModel.items.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "photo.on.rectangle")
                            .font(.system(size: 36, weight: .light))
                            .foregroundColor(SwipiTheme.textSecondary)
                        Text("No \(title.lowercased()) found")
                            .font(.system(size: 21, weight: .semibold))
                            .tracking(0.231)
                            .foregroundColor(SwipiTheme.textPrimary)
                        Text("All items in this category have been cleaned or queued.")
                            .font(.system(size: 14, weight: .regular))
                            .tracking(-0.224)
                            .foregroundColor(SwipiTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVGrid(columns: columns, spacing: 2) {
                            ForEach(viewModel.items) { item in
                                MediaGridCell(
                                    item: item,
                                    isSelected: viewModel.selectedItems.contains(item),
                                    isSelectMode: isSelectMode
                                )
                                .equatable()
                                .background(
                                    Group {
                                        if isSelectMode {
                                            GeometryReader { geo in
                                                Color.clear
                                                    .preference(key: CellFramePreference.self, value: [item.id: geo.frame(in: .named("grid"))])
                                            }
                                        }
                                    }
                                )
                                .onTapGesture {
                                    if isSelectMode {
                                        UISelectionFeedbackGenerator().selectionChanged()
                                        viewModel.toggleSelection(for: item)
                                    } else {
                                        previewItem = item
                                    }
                                }
                            }
                        }
                        .padding(.bottom, 24)
                        .coordinateSpace(name: "grid")
                        .gesture(
                            isSelectMode ?
                            DragGesture(minimumDistance: 10)
                                .onChanged { value in
                                    let location = value.location
                                    let startLocation = value.startLocation

                                    if dragStartItemID == nil {
                                        if let startID = cellFrames.first(where: { $0.value.contains(startLocation) })?.key {
                                            dragStartItemID = startID
                                            initiallySelectedItems = viewModel.selectedItems
                                        }
                                    }

                                    guard let startID = dragStartItemID,
                                          let currentID = cellFrames.first(where: { $0.value.contains(location) })?.key else {
                                        return
                                    }

                                    guard let startIndex = viewModel.items.firstIndex(where: { $0.id == startID }),
                                          let currentIndex = viewModel.items.firstIndex(where: { $0.id == currentID }) else {
                                        return
                                    }

                                    let minIdx = min(startIndex, currentIndex)
                                    let maxIdx = max(startIndex, currentIndex)
                                    let rangeItems = viewModel.items[minIdx...maxIdx]

                                    let wasSelected = initiallySelectedItems.contains(where: { $0.id == startID })
                                    let selectMode = !wasSelected

                                    var newSelection = initiallySelectedItems
                                    for item in rangeItems {
                                        if selectMode {
                                            newSelection.insert(item)
                                        } else {
                                            newSelection.remove(item)
                                        }
                                    }
                                    viewModel.selectedItems = newSelection
                                }
                                .onEnded { _ in
                                    dragStartItemID = nil
                                    initiallySelectedItems = []
                                }
                            : nil
                        )
                    }
                    .onPreferenceChange(CellFramePreference.self) { frames in
                        if isSelectMode {
                            self.cellFrames = frames
                        }
                    }
                    .safeAreaInset(edge: .bottom) {
                        if isSelectMode && !viewModel.selectedItems.isEmpty {
                            VStack(spacing: 0) {
                                AzurePillButton(
                                    title: "Move \(viewModel.selectedItems.count) to Queue",
                                    icon: "trash.fill",
                                    tint: SwipiTheme.dangerRed
                                ) {
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    queueManager.enqueue(Array(viewModel.selectedItems))
                                    viewModel.deselectAll()
                                    isSelectMode = false
                                }
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                            }
                            .background(
                                SwipiTheme.bandAlt
                                    .overlay(
                                        Rectangle()
                                            .fill(SwipiTheme.hairline)
                                            .frame(height: 0.5),
                                        alignment: .top
                                    )
                            )
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                }
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isSelectMode && !viewModel.selectedItems.isEmpty)
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(item: $previewItem) { item in
            MediaPreviewView(item: item, onDelete: {
                queueManager.enqueue([item])
                previewItem = nil
            })
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Responsive Top Navigation Bar
    private var topNavBar: some View {
        HStack(spacing: 10) {
            if !isEmbedded {
                DarkCircleIconButton(icon: "arrow.left", accessibilityLabel: "Back") {
                    dismiss()
                }
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .tracking(-0.374)
                    .foregroundColor(SwipiTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if !viewModel.isLoading {
                    Text("\(viewModel.items.count) items")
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
                if !isSelectMode && !viewModel.items.isEmpty {
                    Menu {
                        ForEach(MediaSortOption.allCases) { option in
                            Button {
                                UISelectionFeedbackGenerator().selectionChanged()
                                viewModel.setSortOption(option)
                            } label: {
                                if viewModel.sortOption == option {
                                    Label(option.rawValue, systemImage: "checkmark")
                                } else {
                                    Text(option.rawValue)
                                }
                            }
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .fill(SwipiTheme.controlSurface)
                            Image(systemName: "arrow.up.arrow.down")
                                .font(.system(size: 14, weight: .regular))
                                .foregroundColor(SwipiTheme.textPrimary)
                        }
                        .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Sort media")
                }

                if isSelectMode && !viewModel.items.isEmpty {
                    Button(viewModel.selectedItems.count == viewModel.items.count ? "None" : "All") {
                        if viewModel.selectedItems.count == viewModel.items.count {
                            viewModel.deselectAll()
                        } else {
                            viewModel.selectAll()
                        }
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .tracking(-0.224)
                    .foregroundColor(SwipiTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .background(Capsule().fill(SwipiTheme.controlSurface))
                    .buttonStyle(AppleScaleButtonStyle())
                }

                if !viewModel.items.isEmpty {
                    Button(isSelectMode ? "Done" : "Select") {
                        isSelectMode.toggle()
                        if !isSelectMode {
                            viewModel.deselectAll()
                            self.cellFrames.removeAll()
                        }
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .tracking(-0.224)
                    .foregroundColor(isSelectMode ? SwipiTheme.onGreenInk : SwipiTheme.linkGreenOnDark)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(
                        Capsule()
                            .fill(isSelectMode ? SwipiTheme.accentGreen : SwipiTheme.controlSurface)
                    )
                    .buttonStyle(AppleScaleButtonStyle())
                }
            }
        }
    }
}

struct MediaGridCell: View, Equatable {
    let item: MediaItem
    let isSelected: Bool
    let isSelectMode: Bool
    @State private var image: UIImage? = nil
    @State private var requestID: PHImageRequestID? = nil

    static func == (lhs: MediaGridCell, rhs: MediaGridCell) -> Bool {
        return lhs.item.id == rhs.item.id &&
               lhs.isSelected == rhs.isSelected &&
               lhs.isSelectMode == rhs.isSelectMode
    }

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay(
                GeometryReader { geo in
                    ZStack(alignment: .bottomTrailing) {
                        if let img = image {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(width: geo.size.width, height: geo.size.height)
                                .clipped()
                        } else {
                            SwipiTheme.bandAlt
                                .frame(width: geo.size.width, height: geo.size.height)
                        }

                        if isSelected {
                            SwipiTheme.accentBlue.opacity(0.30)
                        }

                        if isSelectMode {
                            VStack {
                                HStack {
                                    Spacer()
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 20))
                                        .foregroundColor(isSelected ? SwipiTheme.accentBlue : .white.opacity(0.85))
                                        .background(Circle().fill(isSelected ? Color.white : Color.black.opacity(0.35)))
                                        .padding(6)
                                }
                                Spacer()
                            }
                        }

                        if item.size > 0 {
                            Text(item.sizeString)
                                .font(.system(size: 10, weight: .semibold))
                                .monospacedDigit()
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.black.opacity(0.72)))
                                .foregroundColor(.white)
                                .padding(5)
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                }
                .allowsHitTesting(false)
            )
            .clipped()
            .contentShape(Rectangle())
            .overlay(
                Rectangle()
                    .strokeBorder(isSelected ? SwipiTheme.accentBlue : Color.clear, lineWidth: 2)
                    .allowsHitTesting(false)
            )
            .onAppear {
                loadImage()
            }
            .onChange(of: item.id) { _, _ in
                cancelImageLoad()
                image = nil
                loadImage()
            }
            .onDisappear {
                cancelImageLoad()
            }
    }

    private func loadImage() {
        let requestedID = item.id
        if let cached = ImageCache.shared.get(requestedID) {
            self.image = cached
            return
        }

        let manager = PHImageManager.default()
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .opportunistic

        self.requestID = manager.requestImage(for: item.asset, targetSize: CGSize(width: 240, height: 240), contentMode: .aspectFill, options: options) { result, _ in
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

    private func cancelImageLoad() {
        if let id = requestID {
            PHImageManager.default().cancelImageRequest(id)
            self.requestID = nil
        }
    }
}
