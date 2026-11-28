<p align="center">
  <img src="CleanSwipe/Assets.xcassets/AppIcon.appiconset/Swipi-dark.png" width="124" alt="Swipi App Icon" />
</p>

<h1 align="center">Swipi (CleanSwipe)</h1>

<p align="center">
  <strong>Clean your iPhone photo library in seconds.</strong><br/>
  A fast, privacy-first, native SwiftUI iOS gallery cleaner with swipe-to-clean mechanics, smart category filters, and a safe two-step delete queue.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-iOS-0D0E10?style=flat-square&logo=apple&logoColor=9BE55A" alt="Platform iOS" />
  <img src="https://img.shields.io/badge/Swift-5-0D0E10?style=flat-square&logo=swift&logoColor=FF5A1F" alt="Swift 5" />
  <img src="https://img.shields.io/badge/UI-SwiftUI-0D0E10?style=flat-square&logo=swift&logoColor=9BE55A" alt="SwiftUI" />
  <img src="https://img.shields.io/badge/License-MIT-9BE55A?style=flat-square" alt="MIT License" />
</p>

---

## Overview

**Swipi** (`CleanSwipe`) is a native iOS utility designed to help you reclaim gigabytes of storage from your Apple Photos library without the tedium of scrolling through thousands of items one by one.

Built around a flat, high-contrast dark interface with lime-green (`#9BE55A`) and coral-orange (`#FF5A1F`) accents, Swipi keeps everything 100% on-device using Apple's PhotoKit framework.

---

## Key Features

- **Single-Screen Home Dashboard**: Live total storage breakdown, proportional Photos vs. Videos bar, quick-access 2x2 category cards, and a pull-up or tap `Let's Swipe` launcher.
- **Swipe Cleaner**: Fast card-stack review with reactive green (`KEEP`) and orange-red (`TRASH`) visual feedback, tactile haptics, undo support, and live session progress.
- **Smart Category Cleaners**:
  - **Largest Files**: Surface the heaviest photos and videos first to free up maximum space quickly.
  - **All Videos**: Browse and sort clips by size, newest, or oldest.
  - **WA Cleaner**: Detect and clean WhatsApp chat media clutter.
  - **Screenshots**: Bulk-prune old captures in a 3-column grid with drag-to-select.
- **Fullscreen Media Preview**: Tap any photo or video to inspect it fullscreen with pinch-to-zoom (up to 4x), double-tap zoom, video playback controls, and Live Photo support.
- **Safe Two-Step Delete Queue**: Swiping or selecting items stages them in a persistent 2-column zoomable queue with 1-tap `Keep` restore. Nothing is deleted from Photos until you explicitly confirm, and deleted items still go to Apple Photos' *Recently Deleted* album for 30 days.
- **Live Queue Sync**: Items staged in the queue or permanently deleted disappear immediately across all categories and reappear instantly if restored.

---

## Best Use Cases

| Scenario | Recommended Workflow in Swipi |
| :--- | :--- |
| **Low iPhone storage warning** | Open **Largest Files** or **All Videos** (sorted *Largest First*) to clear heavy 4K clips in under a minute. |
| **WhatsApp group media buildup** | Open **WA Cleaner**, drag-select forwarded images/videos, and stage them into the Delete Queue. |
| **Hundreds of old screenshots** | Open **Screenshots**, drag across rows to batch-select receipts/memes, and review them in the queue. |
| **Casual daily gallery cleanup** | Pull up the **Let's Swipe** deck on Home to triage photos and videos with simple left/right gestures. |
| **Double-checking before deleting** | Open **Delete Queue**, tap any thumbnail to zoom in fullscreen, tap **Keep** to rescue photos, then commit the rest. |

---

## Performance & Privacy

- **100% On-Device & Private**: Swipi uses Apple's local `Photos` (`PhotoKit`) framework only. No photos, metadata, or analytics ever leave your device.
- **Fast Cold Launch**: Asset size and filename caches are stored in a dedicated binary property list inside `Library/Caches` (off the main thread), avoiding `UserDefaults` plist bloat.
- **Off-Main-Thread Analytics**: Library aggregation and sorting run on dedicated background queues (`statsQueue` and `.userInitiated`), keeping UI interactions and GPU-driven animations smooth even on libraries with 10,000+ items.
- **Accurate Grid Hit-Testing & Thumbnail Caching**: `NSCache`-backed thumbnails with request cancellation and clipped hit-test bounds prevent scroll stutter and tap misalignment.

---

## Installation

### Option 1: Build & Run with Xcode (Recommended)

**Prerequisites**
- macOS with **Xcode** installed
- An Apple ID (free personal team works for local device testing)
- An iPhone running iOS

**Steps**
1. Clone the repository:
   ```bash
   git clone https://github.com/Adrianbahri/Swipi.git
   cd Swipi
   ```
2. Open the project in Xcode:
   ```bash
   open CleanSwipe.xcodeproj
   ```
3. In Xcode, select the **CleanSwipe** target, then open **Signing & Capabilities**:
   - Select your own **Team** (your Apple ID).
   - Change the **Bundle Identifier** to something unique (for example: `com.yourname.CleanSwipe`).
4. Connect your iPhone via USB, select it as the run destination, and press **Cmd + R** (`Run`).
5. On your iPhone, if prompted for an untrusted developer certificate, go to **Settings > General > VPN & Device Management** and trust your developer profile.

### Option 2: Sideload an `.ipa`

If you build or obtain a `.ipa` package:
- Re-sign and install it to your iPhone using **AltStore**, **SideStore**, or **Sideloadly** with your own Apple ID.
- Note: Free Apple Developer accounts require refreshing sideloaded apps every 7 days.

---

## Architecture & Project Structure

Swipi follows **MVVM (Model-View-ViewModel)** with decoupled service singletons and Combine-driven reactive state:

```text
CleanSwipe/
├── CleanSwipeApp.swift                  # App entry point
├── ContentView.swift                    # Root view container
├── Models/
│   └── MediaItem.swift                  # PHAsset wrapper + cached size/date formatters
├── Services/
│   ├── PhotoManager.swift               # PhotoKit queries, binary plist cache, batch delete
│   └── DeleteQueueManager.swift         # Persistent queue state + Combine deletion events
├── Theme/
│   └── SwipiTheme.swift                 # Flat color tokens, button styles, cached thumbnails
├── ViewModels/
│   ├── DashboardViewModel.swift         # Background stats aggregation & queue sync
│   ├── MediaListViewModel.swift         # Category filtering & sorting
│   └── SwipeCleanerViewModel.swift      # Card stack state & undo history
└── Views/
    ├── DashboardView.swift              # Non-scrolling Home with 2x2 cards & storage hero
    ├── SwipiInteractiveComponents.swift # Broom vector, curved text, broom loader, deck launcher
    ├── SwipeCleanerView.swift           # Swipe cards, reactive overlays & haptics
    ├── MediaListView.swift              # 3-column grid with sort menu & drag-to-select
    ├── MediaPreviewView.swift           # Fullscreen zoomable photo/video/Live Photo viewer
    └── DeleteQueueView.swift            # 2-column zoomable delete queue & batch commit
```

---

## Forking, Contributing & Best Practices

Contributions, bug reports, and feature ideas are welcome. To keep the repository clean and aligned with standard open-source workflows:

1. **Fork** this repository to your own GitHub account.
2. **Create a dedicated branch** from `main` using a descriptive prefix:
   - `feat/<short-name>` for new features
   - `fix/<short-name>` for bug fixes
   - `perf/<short-name>` for performance improvements
   - `docs/<short-name>` for documentation updates
   ```bash
   git checkout -b feat/duplicate-photo-finder
   ```
3. **Keep commits clean** using [Conventional Commits](https://www.conventionalcommits.org/):
   ```bash
   git commit -m "feat: add duplicate photo grouping in grid view"
   ```
4. **Never commit secrets or personal signing profiles**: Do not push provisioning profiles, certificates, or private API keys.
5. **Verify before opening a PR**: Ensure the project builds cleanly in Xcode with zero compiler errors or new warnings.
6. **Open a Pull Request** against `main` with a short summary of what changed and screenshots/recordings for UI updates.

---

## License

This project is licensed under the **MIT License**. See [LICENSE](LICENSE) for the full text.

In short, under the MIT License you are free to:
- **Use** the software for personal or commercial projects
- **Fork, modify, and distribute** your own versions
- **Learn from and reuse** the code

**Conditions**:
- Include the original copyright notice and MIT license text in copies or substantial portions of the software.
- The software is provided **"as is"**, without warranty of any kind. Always review items in the Delete Queue before confirming permanent deletion.
