import MicroficheCore
import SwiftUI

/// Library sidebar shared by iPad and iPhone. Section names, row status, and
/// folder actions follow the Mac sidebar; the list itself is the native
/// sidebar so it adopts the system Liquid Glass navigation layer.
struct MobileLibrarySidebar: View {
  let folder: LinkedLibraryFolder?
  @Binding var selection: UUID?
  let onLinkFolder: () -> Void
  let onRemoveFolder: () -> Void

  var body: some View {
    List(selection: $selection) {
      Section("Folders") {
        if let folder {
          MobileFolderRow(folder: folder)
            .tag(folder.id)
            .contextMenu {
              Button("Replace Folder…", systemImage: "arrow.triangle.2.circlepath", action: onLinkFolder)
              Button("Remove Folder", systemImage: "folder.badge.minus", role: .destructive, action: onRemoveFolder)
            }
        } else {
          Text("No folder linked. Link one from Files to start browsing.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .selectionDisabled()
            .accessibilityIdentifier("sidebar.empty")
        }
      }
    }
    .listStyle(.sidebar)
    .navigationTitle("Library")
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button(linkTitle, systemImage: folder == nil ? "folder.badge.plus" : "arrow.triangle.2.circlepath", action: onLinkFolder)
          .help(linkTitle)
          .accessibilityIdentifier("sidebar.link-folder")
      }
    }
    .accessibilityIdentifier("library.sidebar")
  }

  private var linkTitle: String {
    folder == nil ? "Link Folder" : "Replace Folder"
  }
}

private struct MobileFolderRow: View {
  let folder: LinkedLibraryFolder

  var body: some View {
    Label {
      VStack(alignment: .leading, spacing: 2) {
        Text(folder.displayName)
          .lineLimit(1)
        if !folder.isAvailable {
          Text("Unavailable")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
    } icon: {
      Image(systemName: "folder")
    }
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("sidebar.folder.\(folder.displayName)")
  }
}
