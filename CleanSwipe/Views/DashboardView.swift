import SwiftUI
import Photos

struct DashboardView: View {
    @StateObject private var viewModel = DashboardViewModel()
    @State private var hasPermission = false
    
    // Apple Design Colors
    let colorSurfaceBlack = Color.black
    let colorSurfaceTile1 = Color(red: 39/255, green: 39/255, blue: 41/255) // #272729
    let colorPrimary = Color(red: 0/255, green: 102/255, blue: 204/255) // #0066cc
    let colorBodyOnDark = Color.white
    let colorBodyMuted = Color(red: 204/255, green: 204/255, blue: 204/255) // #cccccc
    let colorHairline = Color.white.opacity(0.08)
    
    var body: some View {
        NavigationView {
            ZStack {
                colorSurfaceBlack.ignoresSafeArea()
                
                if hasPermission {
                    if viewModel.isLoading {
                        VStack(spacing: 24) {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: colorPrimary))
                                .scaleEffect(1.2)
                            Text("Analyzing Gallery...")
                                .font(.system(size: 17, weight: .regular))
                                .tracking(-0.374)
                                .foregroundColor(colorBodyMuted)
                        }
                    } else {
                        dashboardContent
                    }
                } else {
                    permissionView
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                checkPermission()
            }
        }
        .preferredColorScheme(.dark)
    }
    
    private var dashboardContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // Header (Hero Display)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Swipi")
                        .font(.system(size: 56, weight: .semibold))
                        .tracking(-0.28)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(red: 41/255, green: 151/255, blue: 255/255), Color(red: 0/255, green: 102/255, blue: 204/255)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Text("A cleaner gallery in seconds.")
                        .font(.system(size: 28, weight: .regular))
                        .tracking(0.196)
                        .foregroundColor(colorBodyMuted)
                }
                .padding(.horizontal, 24)
                .padding(.top, 48)
                .padding(.bottom, 64)
                
                // Storage Overview Card (Utility Card)
                VStack(spacing: 24) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Total Media")
                                .font(.system(size: 14, weight: .semibold))
                                .tracking(-0.224)
                                .foregroundColor(colorBodyMuted)
                            Text("\(viewModel.totalPhotos + viewModel.totalVideos + viewModel.totalScreenshots)")
                                .font(.system(size: 40, weight: .semibold))
                                .tracking(0)
                                .foregroundColor(colorBodyOnDark)
                        }
                        Spacer()
                    }
                    
                    Divider()
                        .background(colorHairline)
                    
                    HStack(spacing: 0) {
                        StatItem(title: "Photos", value: "\(viewModel.totalPhotos)", color: colorBodyOnDark)
                        Spacer()
                        StatItem(title: "Videos", value: "\(viewModel.totalVideos)", color: colorBodyOnDark)
                        Spacer()
                        StatItem(title: "Screenshots", value: "\(viewModel.totalScreenshots)", color: colorBodyOnDark)
                    }
                    
                    // Size loading indicator
                    if viewModel.isLoadingSizes {
                        HStack(spacing: 8) {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: colorPrimary))
                                .scaleEffect(0.7)
                            Text("Calculating sizes…")
                                .font(.system(size: 13, weight: .regular))
                                .foregroundColor(colorBodyMuted)
                        }
                        .transition(.opacity)
                    } else if viewModel.totalSize > 0 {
                        Text(viewModel.totalSizeFormatted)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(colorPrimary)
                            .transition(.opacity)
                    }
                }
                .padding(24)
                .background(colorSurfaceTile1)
                .cornerRadius(18) // {rounded.lg}
                .padding(.horizontal, 24)
                .padding(.bottom, 48)
                .animation(.easeInOut(duration: 0.3), value: viewModel.isLoadingSizes)
                
                // Features List
                VStack(spacing: 16) {
                    let mediaReady = !viewModel.allMedia.isEmpty
                    
                    NavigationLink(destination: SwipeCleanerView(allMedia: viewModel.allMedia)) {
                        FeatureRow(title: "Swipe Cleaner", subtitle: mediaReady ? "Quickly review and delete" : "Loading…", icon: "hand.draw.fill", iconColor: .green)
                    }
                    .disabled(!mediaReady)
                    .opacity(mediaReady ? 1 : 0.5)
                    
                    NavigationLink(destination: MediaListView(viewModel: MediaListViewModel(filterType: .largestFiles, allMedia: viewModel.allMedia), title: "Largest Files")) {
                        FeatureRow(title: "Largest Files", subtitle: mediaReady ? (viewModel.isLoadingSizes ? "Calculating sizes…" : "Free up massive space") : "Loading…", icon: "arrow.down.circle.fill", iconColor: .orange)
                    }
                    .disabled(!mediaReady || viewModel.isLoadingSizes)
                    .opacity((mediaReady && !viewModel.isLoadingSizes) ? 1 : 0.5)
                    
                    NavigationLink(destination: MediaListView(viewModel: MediaListViewModel(filterType: .screenshots, allMedia: viewModel.allMedia), title: "Screenshots")) {
                        FeatureRow(title: "Screenshots", subtitle: mediaReady ? "Clear old receipts & memes" : "Loading…", icon: "camera.viewfinder", iconColor: .purple)
                    }
                    .disabled(!mediaReady)
                    .opacity(mediaReady ? 1 : 0.5)
                    
                    NavigationLink(destination: MediaListView(viewModel: MediaListViewModel(filterType: .largeVideos, allMedia: viewModel.allMedia), title: "All Videos")) {
                        FeatureRow(title: "All Videos", subtitle: mediaReady ? (viewModel.isLoadingSizes ? "Calculating sizes…" : "Sorted by size") : "Loading…", icon: "play.rectangle.fill", iconColor: .blue)
                    }
                    .disabled(!mediaReady || viewModel.isLoadingSizes)
                    .opacity((mediaReady && !viewModel.isLoadingSizes) ? 1 : 0.5)
                    
                    // WhatsApp Media
                    NavigationLink(destination: MediaListView(viewModel: MediaListViewModel(filterType: .whatsapp, allMedia: viewModel.allMedia), title: "WhatsApp Media")) {
                        FeatureRow(title: "WhatsApp Media", subtitle: mediaReady ? "\(viewModel.totalWhatsApp) items" : "Loading…", icon: "message.fill", iconColor: Color(red: 37/255, green: 211/255, blue: 102/255))
                    }
                    .disabled(!mediaReady)
                    .opacity(mediaReady ? 1 : 0.5)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 80)
                .animation(.easeInOut(duration: 0.3), value: viewModel.isLoadingSizes)
            }
            .frame(maxWidth: .infinity, alignment: .leading) // Memastikan seluruh lebar layar bisa di-scroll
        }
    }
    
    private var permissionView: some View {
        VStack(spacing: 32) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 64, weight: .light))
                .foregroundColor(colorBodyOnDark)
            
            VStack(spacing: 16) {
                Text("Access Required")
                    .font(.system(size: 40, weight: .semibold))
                    .tracking(0)
                    .foregroundColor(colorBodyOnDark)
                
                Text("CleanSwipe needs access to your photo library to find and clean up large files and duplicates.")
                    .font(.system(size: 17, weight: .regular))
                    .tracking(-0.374)
                    .lineSpacing(1.47 * 17 - 17)
                    .foregroundColor(colorBodyMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 48)
            }
            
            Button(action: {
                PhotoManager.shared.requestPermission { granted in
                    self.hasPermission = granted
                    if granted {
                        viewModel.analyzeGallery()
                    }
                }
            }) {
                Text("Grant Access")
                    .font(.system(size: 17, weight: .regular))
                    .tracking(-0.374)
                    .foregroundColor(.white)
                    .padding(.vertical, 11)
                    .padding(.horizontal, 22)
                    .frame(minWidth: 200)
                    .background(colorPrimary)
                    .clipShape(Capsule())
            }
            .padding(.top, 16)
        }
    }
    
    private func checkPermission() {
        if PhotoManager.shared.authorizationStatus == .authorized || PhotoManager.shared.authorizationStatus == .limited {
            hasPermission = true
            viewModel.analyzeGallery()
        }
    }
}

struct StatItem: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: 21, weight: .semibold))
                .tracking(0.231)
                .foregroundColor(color)
            Text(title)
                .font(.system(size: 14, weight: .regular))
                .tracking(-0.224)
                .foregroundColor(Color(red: 204/255, green: 204/255, blue: 204/255))
        }
    }
}

struct FeatureRow: View {
    let title: String
    let subtitle: String
    let icon: String
    let iconColor: Color
    
    let colorSurfaceTile1 = Color(red: 39/255, green: 39/255, blue: 41/255)
    
    var body: some View {
        HStack(spacing: 16) {
            // Apple Settings-style colored squircle icon
            ZStack {
                iconColor
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(.white)
            }
            .frame(width: 40, height: 40)
            .cornerRadius(10) // {rounded.sm} squircle
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .tracking(-0.374)
                    .foregroundColor(.white)
                
                Text(subtitle)
                    .font(.system(size: 14, weight: .regular))
                    .tracking(-0.224)
                    .foregroundColor(Color(red: 204/255, green: 204/255, blue: 204/255))
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.3))
        }
        .padding(24)
        .background(colorSurfaceTile1)
        .cornerRadius(18)
    }
}
