<p align="center">
  <img src="CleanSwipe/Assets.xcassets/AppIcon.appiconset/Swipi-dark.png" width="88" alt="Swipi app icon" />
</p>

<h1 align="center">Swipi</h1>

<p align="center">Review your iPhone photos and videos one card at a time. You decide what goes.</p>

<p align="center"><a href="#your-first-swipe">Your first swipe</a> · <a href="#pick-a-category">Pick a category</a> · <a href="#install-on-iphone">Install on iPhone</a></p>

## Your first swipe

Open **Let’s Swipe** from the home screen. Each card shows one photo or video.

| ← Swipe left | Swipe right → |
| :--- | :--- |
| **Keep** the item in Photos and move to the next card. | **Queue** the item for deletion and keep reviewing. |

Changed your mind? Tap **Undo** to bring the last card back. When you finish, open the **Delete Queue**. Tap **Keep** on anything you want to save, then confirm deletion of the remaining items in Photos.

## Pick a category

You can start with a smaller part of your library straight from the home screen.

| If you want to… | Open |
| :--- | :--- |
| Find out what's taking up the most space | **Largest Files** to review the biggest items first |
| Review just your clips | **All Videos** to sort by size or date |
| Clear a run of old captures | **Screenshots** and drag across the grid to select several |
| Review media saved from chats | **WA Cleaner**, which finds items by WhatsApp album or filename |

## Install on iPhone

**Already have a Swipi IPA?** On your iPhone, open **AltStore Classic → My Apps → +** and choose the IPA.

### Build from source

The project targets iOS 26.5 or later. To build it on a Mac, use Xcode with an iOS SDK that supports that target.

```sh
git clone https://github.com/Adrianbahri/Swipi.git
cd Swipi
open CleanSwipe.xcodeproj
```

1. Select the **CleanSwipe** target. Under **Signing & Capabilities**, choose your development team. If Xcode says the bundle identifier is unavailable, enter a unique one.
2. Connect your iPhone, select it as the run destination, and press **⌘R**.
3. Grant access to the photos and videos you want to review.

## How it works

Swipi uses SwiftUI for the interface and PhotoKit to read the library and request deletions. It caches file sizes and filenames locally so subsequent launches can reuse them. The delete queue stores Photos identifiers and survives an app restart.

- [PhotoManager](CleanSwipe/Services/PhotoManager.swift) reads assets, maintains the cache, and submits deletions to Photos.
- [DeleteQueueManager](CleanSwipe/Services/DeleteQueueManager.swift) saves and restores queued items.
- [SwipeCleanerViewModel](CleanSwipe/ViewModels/SwipeCleanerViewModel.swift) handles filters, swipe decisions, and undo.

## Contributing

Branch from `main` and use a prefix such as `fix/`, `feat/`, `perf/`, or `docs/`. Use Conventional Commits. For interface changes, include a screenshot or recording in the pull request. Check that the project builds in Xcode and keep personal signing credentials out of commits.

## License

[MIT](LICENSE)
