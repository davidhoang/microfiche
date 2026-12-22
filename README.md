# Microfiche

Microfiche is a native macOS image library for browsing folders in place. It links to local folders, iCloud Drive, and external volumes without copying the source files.

## Features

- Responsive Grid and List views
- Adjustable thumbnail sizing
- Multiple linked folders and remembered external drives
- iCloud Drive naming, placeholder status, and download recovery
- Contact sheets with drag and drop
- Search by filename, path, tags, labels, comments, source, camera, lens, and capture date
- File-type and tag filters
- Sort by name, capture date, Finder label, or modification date
- Local tags, labels, comments, and source metadata
- EXIF/ImageIO camera and exposure details
- Quick preview and focused detail view
- Fit / pixel-accurate 100% photo inspection with drag-to-pan in detail view
- Rename, Reveal in Finder, Open, Copy Path, Share, and Move to Trash
- Keyboard navigation and macOS accessibility support

## Development

Open `Microfiche.xcodeproj` in Xcode and run the **Microfiche** scheme on macOS.

### iPad (preview)

The **MicrofichePad** scheme is an early iPad slice: link one folder from Files, browse a grid in place, open a focused detail view with the same Fit / 100% inspection model as the Mac, and show File Info and Technical metadata in a trailing inspector (a sheet in compact width). Shared types, folder bookmarks, and platform-neutral state such as the photo viewport and inspector presentation live in the local Swift package `Packages/MicroficheCore`.

### iPhone Duo (preview)

The **MicrofichePhone** scheme targets iPhone Duo using size classes (compact outer display, regular inner): library sidebar, photo grid, and detail column expand together when space allows, following Apple’s [Designing for iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo) guidance. Sidebar, grid, detail, inspector, and indexer code is shared in `MicroficheMobile/`.

### Cross-platform consistency

Mac, iPad, and iPhone share one vocabulary: a **Library** sidebar with a **Folders** section, fitted thumbnails with the same selection chrome, an **Info** inspector with the same sections and copy, and Fit / 100% photo inspection. Platform differences follow the Human Interface Guidelines (for example, a sheet inspector in compact width and touch gestures instead of pointer shortcuts). See [Cross-Platform Consistency](design.md#cross-platform-consistency-mac-ipad-iphone) in `design.md` for the full table and the features that remain Mac-only.

Before changing user-visible behavior, read [TESTING.md](TESTING.md). A successful build verifies compilation only; interaction changes must also cover every affected state and transition, including repeated use without relaunching. Repository-wide contributor rules are in [AGENTS.md](AGENTS.md).

Command-line verification with the Xcode beta toolchain used by this repository:

```sh
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer \
  xcodebuild -project Microfiche.xcodeproj \
  -scheme Microfiche \
  -configuration Debug \
  -destination 'platform=macOS' test
```

The Debug configuration uses local ad-hoc signing so revoked or unavailable development certificates do not prevent local builds. Configure a valid Apple Development team for distribution builds.
