import MicroficheCore
import SwiftUI
import UniformTypeIdentifiers

/// iPhone Duo shell: the compact outer display shows one column at a time; the
/// regular inner display expands to library | grid | detail, Mail-style, per
/// Apple's iPhone Duo guidance. Shared components keep naming, controls, and
/// inspector behavior identical to iPad and Mac.
struct DuoContentView: View {
  @EnvironmentObject private var library: MobileLibraryModel
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  @State private var selectedImageID: UUID?
  @State private var compactNavigationPath: [UUID] = []
  @State private var sidebarSelection: UUID?
  @State private var isFolderImporterPresented = false
  @State private var thumbnailSize = GridThumbnailSizing.compactDefault
  @State private var columnVisibility = NavigationSplitViewVisibility.automatic
  @State private var preferredCompactColumn = NavigationSplitViewColumn.sidebar

  private var isCompact: Bool { horizontalSizeClass == .compact }

  private var selectedImage: ImageFile? {
    guard let selectedImageID else { return nil }
    return library.images.first { $0.id == selectedImageID }
  }

  var body: some View {
    NavigationSplitView(
      columnVisibility: $columnVisibility,
      preferredCompactColumn: $preferredCompactColumn
    ) {
      MobileLibrarySidebar(
        folder: library.storage.linkedFolder,
        selection: $sidebarSelection,
        onLinkFolder: presentFolderImporter,
        onRemoveFolder: { library.removeLinkedFolder() }
      )
      .navigationSplitViewColumnWidth(min: isCompact ? 0 : 220, ideal: 260, max: 300)
    } content: {
      gridColumn
        .navigationSplitViewColumnWidth(min: isCompact ? 0 : 280, ideal: 360)
    } detail: {
      detailColumn
    }
    .navigationSplitViewStyle(.balanced)
    .onAppear(perform: syncSidebarSelection)
    .onChange(of: library.storage.linkedFolder?.id) { _, _ in
      resetBrowsingState()
      syncSidebarSelection()
    }
    .onChange(of: sidebarSelection) { _, newSelection in
      if newSelection != nil {
        preferredCompactColumn = .content
      }
    }
    .onChange(of: preferredCompactColumn) { _, column in
      if isCompact, column == .sidebar {
        sidebarSelection = nil
      }
    }
    .onChange(of: horizontalSizeClass) { _, _ in
      // Keep the same image on screen when the device folds or unfolds.
      if isCompact {
        compactNavigationPath = selectedImageID.map { [$0] } ?? []
      } else {
        columnVisibility = .automatic
        compactNavigationPath = []
        syncSidebarSelection()
      }
    }
    .fileImporter(
      isPresented: $isFolderImporterPresented,
      allowedContentTypes: [.folder],
      allowsMultipleSelection: false
    ) { result in
      if case .success(let urls) = result, let url = urls.first {
        library.linkImportedFolder(url)
      }
    }
  }

  @ViewBuilder
  private var gridColumn: some View {
    if isCompact {
      NavigationStack(path: $compactNavigationPath) {
        libraryCanvas
          .navigationDestination(for: UUID.self) { imageID in
            if let file = library.images.first(where: { $0.id == imageID }) {
              MobilePhotoDetailScreen(file: file)
            } else {
              MobileImageUnavailableView()
            }
          }
      }
    } else {
      libraryCanvas
    }
  }

  @ViewBuilder
  private var libraryCanvas: some View {
    let phase = library.browsingPhase
    Group {
      if phase == .ready {
        IPadGridView(
          images: library.images,
          selectedImageID: $selectedImageID,
          thumbnailSize: thumbnailSize,
          tapOpensDetail: true,
          onOpenDetail: openPhotoDetail
        )
        .toolbar {
          ThumbnailSizeToolbarItem(size: $thumbnailSize, isCompact: isCompact)
        }
      } else {
        MobileLibraryStateView(
          phase: phase,
          onLinkFolder: presentFolderImporter,
          onRetry: { library.retryLinkedFolder() }
        )
      }
    }
    .navigationTitle(library.storage.linkedFolder?.displayName ?? "Photos")
  }

  @ViewBuilder
  private var detailColumn: some View {
    if !isCompact, let selectedImage {
      MobilePhotoDetailScreen(file: selectedImage)
    } else {
      ContentUnavailableView(
        "No Image Selected",
        systemImage: "photo",
        description: Text("Select an image in the grid to view it here.")
      )
    }
  }

  private func openPhotoDetail(_ id: UUID) {
    selectedImageID = id
    if isCompact {
      compactNavigationPath.append(id)
    }
  }

  private func presentFolderImporter() {
    isFolderImporterPresented = true
  }

  private func syncSidebarSelection() {
    let folderID = library.storage.linkedFolder?.id
    sidebarSelection = folderID
    if folderID == nil {
      preferredCompactColumn = .sidebar
    }
  }

  private func resetBrowsingState() {
    selectedImageID = nil
    compactNavigationPath = []
  }
}
