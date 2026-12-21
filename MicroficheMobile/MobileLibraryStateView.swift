import MicroficheCore
import SwiftUI

/// Canvas states shared by iPad and iPhone, using the Mac canvas copy where
/// the situations match.
struct MobileLibraryStateView: View {
  let phase: LibraryBrowsingPhase
  let onLinkFolder: () -> Void
  let onRetry: () -> Void

  var body: some View {
    switch phase {
    case .noFolder:
      ContentUnavailableView {
        Label("No images yet", systemImage: "photo.on.rectangle.angled")
      } description: {
        Text("Link a folder from Files to browse images where they already live.")
      } actions: {
        Button("Link a Folder", action: onLinkFolder)
          .buttonStyle(.borderedProminent)
          .accessibilityIdentifier("library.link-folder")
      }
      .accessibilityIdentifier("library.empty")

    case .unavailable(let folderName):
      ContentUnavailableView {
        Label("Location unavailable", systemImage: "externaldrive.badge.xmark")
      } description: {
        Text("Reconnect the location that holds \(folderName), then try again.")
      } actions: {
        Button("Try Again", action: onRetry)
          .buttonStyle(.borderedProminent)
          .keyboardShortcut(.defaultAction)
          .accessibilityIdentifier("library-location.retry")
        Button("Replace Folder", action: onLinkFolder)
          .accessibilityIdentifier("library-location.replace")
      }
      .accessibilityIdentifier("library-location.unavailable")

    case .indexing:
      ProgressView("Indexing images…")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("library.indexing")

    case .empty:
      ContentUnavailableView(
        "No images yet",
        systemImage: "photo",
        description: Text("This folder has no supported image files.")
      )
      .accessibilityIdentifier("library.empty")

    case .ready:
      EmptyView()
    }
  }
}
