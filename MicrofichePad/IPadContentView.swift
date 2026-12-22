import MicroficheCore
import SwiftUI
import UniformTypeIdentifiers

/// iPad shell: sidebar and library canvas in a split view, with image detail
/// pushed on the canvas stack and an inspector that follows the selection,
/// matching the Mac window structure.
struct IPadContentView: View {
  @EnvironmentObject private var library: MobileLibraryModel
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  @State private var selectedImageID: UUID?
  @State private var navigationPath: [UUID] = []
  @State private var sidebarSelection: UUID?
  @State private var preferredCompactColumn = NavigationSplitViewColumn.sidebar
  @State private var isFolderImporterPresented = false
  @State private var thumbnailSize = GridThumbnailSizing.regularDefault
  @PersistedInspectorState("libraryMetadataInspectorPresented", prefersColumnByDefault: false)
  private var libraryInspector

  private var isCompact: Bool { horizontalSizeClass == .compact }

  private var selectedImage: ImageFile? {
    guard let selectedImageID else { return nil }
    return library.images.first { $0.id == selectedImageID }
  }

  /// Like the Mac library inspector, this one steps aside while detail is open;
  /// the detail view has its own.
  private var hasInspectableSelection: Bool {
    selectedImage != nil && navigationPath.isEmpty
  }

  var body: some View {
    NavigationSplitView(preferredCompactColumn: $preferredCompactColumn) {
      MobileLibrarySidebar(
        folder: library.storage.linkedFolder,
        selection: $sidebarSelection,
        onLinkFolder: presentFolderImporter,
        onRemoveFolder: { library.removeLinkedFolder() }
      )
    } detail: {
      NavigationStack(path: $navigationPath) {
        libraryCanvas
          .navigationTitle(library.storage.linkedFolder?.displayName ?? "Photos")
          .navigationDestination(for: UUID.self) { imageID in
            if let file = library.images.first(where: { $0.id == imageID }) {
              MobilePhotoDetailScreen(file: file)
            } else {
              MobileImageUnavailableView()
            }
          }
      }
    }
    .navigationSplitViewStyle(.balanced)
    .onAppear(perform: syncSidebarSelection)
    .onChange(of: library.storage.linkedFolder?.id) { _, _ in
      resetBrowsingState()
      syncSidebarSelection()
    }
    .onChange(of: sidebarSelection) { _, newSelection in
      if newSelection != nil {
        preferredCompactColumn = .detail
      }
    }
    .onChange(of: preferredCompactColumn) { _, column in
      // Returning to the sidebar in compact width clears the row so tapping it
      // again navigates forward.
      if isCompact, column == .sidebar {
        sidebarSelection = nil
      }
    }
    .onChange(of: horizontalSizeClass) { _, _ in
      libraryInspector.sizeClassChanged()
      if !isCompact {
        syncSidebarSelection()
      }
    }
    .onChange(of: selectedImageID) { _, newID in
      libraryInspector.selectionChanged(hasSelection: newID != nil)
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
  private var libraryCanvas: some View {
    let phase = library.browsingPhase
    if phase == .ready {
      IPadGridView(
        images: library.images,
        selectedImageID: $selectedImageID,
        thumbnailSize: thumbnailSize,
        tapOpensDetail: isCompact,
        onOpenDetail: { navigationPath.append($0) }
      )
      .toolbar {
        ThumbnailSizeToolbarItem(size: $thumbnailSize, isCompact: isCompact)
        ToolbarItem(placement: .primaryAction) {
          InspectorToggleButton(
            isPresented: libraryInspector.isPresented(
              isCompact: isCompact,
              hasSelection: hasInspectableSelection
            ),
            isEnabled: selectedImage != nil,
            isCompact: isCompact,
            identifier: "inspector.toggle"
          ) {
            libraryInspector.toggle(isCompact: isCompact, hasSelection: selectedImage != nil)
          }
        }
      }
      .microficheInspector(
        isCompact: isCompact,
        hasSelection: hasInspectableSelection,
        state: $libraryInspector
      ) {
        IPadInspectorView(file: selectedImage)
      }
    } else {
      MobileLibraryStateView(
        phase: phase,
        onLinkFolder: presentFolderImporter,
        onRetry: { library.retryLinkedFolder() }
      )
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
    navigationPath = []
  }
}
