import SwiftUI
import Photos
import PhotosUI

struct CellFramePreference: PreferenceKey {
    typealias Value = [String: CGRect]
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

struct SkeletonCell: View {
    @State private var isAnimating = false
    
    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color(red: 39/255, green: 39/255, blue: 41/255))
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 100, maxHeight: 120)
            .opacity(isAnimating ? 0.4 : 1.0)
            .onAppear {
                withAnimation(Animation.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                    isAnimating = true
                }
            }
    }
}

struct MediaListView: View {
    @StateObject var viewModel: MediaListViewModel
    @ObservedObject private var queueManager = DeleteQueueManager.shared
    let title: String
    
    @State private var isSelectMode = false
    @State private var previewItem: MediaItem? = nil
    @State private var cellFrames: [String: CGRect] = [:]
    @State private var dragStartItemID: String? = nil
    @State private var initiallySelectedItems: Set<MediaItem> = []
    
    let columns = [
        GridItem(.adaptive(minimum: 100, maximum: 120), spacing: 2)
    ]
    
    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                if viewModel.isLoading {
                    // Skeleton Grid Layout
                    LazyVGrid(columns: columns, spacing: 2) {
                        ForEach(0..<18, id: \.self) { _ in
                            SkeletonCell()
                        }
                    }
                    .padding(.top, 2)
                } else {
                    // Loaded Grid Layout
                    LazyVGrid(columns: columns, spacing: 2) {
                        ForEach(viewModel.items) { item in
                            MediaGridCell(item: item, isSelected: viewModel.selectedItems.contains(item), isSelectMode: isSelectMode)
                                .equatable() // Optimization 1: Prevent unnecessary redraws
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
                                        viewModel.toggleSelection(for: item)
                                    } else {
                                        previewItem = item
                                    }
                                }
                        }
                    }
                    .coordinateSpace(name: "grid") // Optimization 2: Static coordinate space on Grid content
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
                    .padding(.top, 2)
                    .padding(.bottom, 90) // Ensure content isn't clipped behind floating button
                }
            }
            .onPreferenceChange(CellFramePreference.self) { frames in
                if isSelectMode {
                    self.cellFrames = frames
                }
            }
            
            // Modern Floating Delete Button
            if isSelectMode && !viewModel.selectedItems.isEmpty {
                Button(action: {
                    queueManager.enqueue(Array(viewModel.selectedItems))
                    withAnimation {
                        viewModel.items.removeAll { viewModel.selectedItems.contains($0) }
                    }
                    viewModel.deselectAll()
                    isSelectMode = false
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "trash.fill")
                        Text("Trash Selected (\(viewModel.selectedItems.count))")
                    }
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(Color.red)
                    .cornerRadius(28)
                    .shadow(color: Color.red.opacity(0.4), radius: 10, x: 0, y: 5)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .padding(.bottom, 20)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: isSelectMode && !viewModel.selectedItems.isEmpty)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 12) {
                    if isSelectMode {
                        Button(viewModel.selectedItems.count == viewModel.items.count ? "Deselect All" : "Select All") {
                            if viewModel.selectedItems.count == viewModel.items.count {
                                viewModel.deselectAll()
                            } else {
                                viewModel.selectAll()
                            }
                        }
                    }
                    
                    Button(isSelectMode ? "Cancel" : "Select") {
                        isSelectMode.toggle()
                        if !isSelectMode {
                            viewModel.deselectAll()
                            self.cellFrames.removeAll()
                        }
                    }
                    .bold()
                }
            }
        }
        .fullScreenCover(item: $previewItem) { item in
            MediaPreviewView(item: item, onDelete: {
                queueManager.enqueue([item])
                withAnimation {
                    viewModel.items.removeAll { $0.id == item.id }
                }
                previewItem = nil
            })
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
        ZStack(alignment: .bottomTrailing) {
            if let img = image {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 100, maxHeight: 120)
                    .clipped()
            } else {
                Color.gray.opacity(0.3)
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 100, maxHeight: 120)
            }
            
            if isSelected {
                Color.black.opacity(0.4)
            }
            
            // Checkmark in the top-right corner
            if isSelectMode {
                VStack {
                    HStack {
                        Spacer()
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20))
                            .foregroundColor(isSelected ? .blue : .white.opacity(0.8))
                            .background(Circle().fill(Color.black.opacity(0.2)))
                            .padding(4)
                    }
                    Spacer()
                }
            }
            
            Text(item.sizeString)
                .font(.caption2)
                .padding(4)
                .background(Color.black.opacity(0.6))
                .foregroundColor(.white)
                .cornerRadius(4)
                .padding(4)
        }
        .onAppear {
            loadImage()
        }
        .onDisappear {
            cancelImageLoad() // Optimization 4: Cancel pending loads if cell scrolls offscreen
        }
    }
    
    private func loadImage() {
        // Optimization 3: Check cache first to avoid redundant loading on scroll
        if let cached = ImageCache.shared.get(item.id) {
            self.image = cached
            return
        }
        
        let manager = PHImageManager.default()
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .opportunistic
        
        self.requestID = manager.requestImage(for: item.asset, targetSize: CGSize(width: 200, height: 200), contentMode: .aspectFill, options: options) { result, _ in
            if let result = result {
                ImageCache.shared.set(item.id, image: result)
                DispatchQueue.main.async {
                    self.image = result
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
