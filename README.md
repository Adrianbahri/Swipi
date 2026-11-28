# Swipi

<img src="CleanSwipe/Assets.xcassets/AppIcon.appiconset/Swipi-dark.png" width="96" alt="Swipi app icon" />

Swipi helps you sort through photos and videos on your iPhone. Swipe left to keep an item or right to add it to the Delete Queue. You can undo the last swipe. When you're ready, open the queue, remove anything you want to keep, and confirm the deletion in Photos.

If you're running low on space, start with **Largest Files** to see which items take up the most room. **Screenshots** lets you drag across the grid to select several captures at once. **WA Cleaner** looks for items in the WhatsApp album and matches common WhatsApp filenames.

## Run on your iPhone

The project targets iOS 26.5 or later. To build it on a Mac, use Xcode with an iOS SDK that supports that target.

```sh
git clone https://github.com/Adrianbahri/Swipi.git
cd Swipi
open CleanSwipe.xcodeproj
```

1. Select the **CleanSwipe** target. Under **Signing & Capabilities**, choose your development team. If Xcode says the bundle identifier is unavailable, enter a unique one.
2. Connect your iPhone, select it as the run destination, and press **⌘R**.
3. Grant access to the photos and videos you want to review.

If you already have a Swipi IPA, open **My Apps → +** in AltStore Classic on your iPhone and select the file.

## How it works

Swipi uses SwiftUI for the interface and PhotoKit to read the library and request deletions. It caches file sizes and filenames locally so subsequent launches can reuse them. The delete queue stores Photos identifiers and survives an app restart.

- [PhotoManager](CleanSwipe/Services/PhotoManager.swift) reads assets, maintains the cache, and submits deletions to Photos.
- [DeleteQueueManager](CleanSwipe/Services/DeleteQueueManager.swift) saves and restores queued items.
- [SwipeCleanerViewModel](CleanSwipe/ViewModels/SwipeCleanerViewModel.swift) handles filters, swipe decisions, and undo.

## Contributing

Branch from `main` and use a prefix such as `fix/`, `feat/`, `perf/`, or `docs/`. Use Conventional Commits. For interface changes, include a screenshot or recording in the pull request. Check that the project builds in Xcode and keep personal signing credentials out of commits.

## License

[MIT](LICENSE)
