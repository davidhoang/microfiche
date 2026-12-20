import MicroficheCore
import SwiftUI
import UniformTypeIdentifiers

/// iPhone Duo shell: compact outer display shows one column; inner / regular width
/// expands to Mail-style library | grid | detail per Apple's Duo HIG.
struct DuoContentView: View {
  @EnvironmentObject private var library: MobileLibraryModel
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  @State private var selectedImageID: UUID?
  @State private var compactNavigationPath: [UUID] = []
  @State private var isInspectorPresented = false
  @State private var isFolderImporterPresented = false
  @State private var folderLinkIntent: FolderLinkIntent = .link
  @State private var thumbnailSize: CGFloat = 100
  @State private var columnVisibility = NavigationSplitViewVisibility.automatic
  @State private var preferredCompactColumn = NavigationSplitViewColumn.sidebar

  private enum FolderLinkIntent {
    case link
    case replace
  }

  private var selectedImage: ImageFile? {
    guard let selectedImageID else { return nil }
    return library.images.first { $0.id == selectedImageID }
  }

  var body: some View {
    NavigationSplitView(
      columnVisibility: $columnVisibility,
      preferredCompactColumn: $preferredCompactColumn
    ) {
      librarySidebar
        .navigationSplitViewColumnWidth(
          min: horizontalSizeClass == .compact ? 0 : 220,
          ideal: 260,
          max: 300
        )
    } content: {
      gridColumn
        .navigationSplitViewColumnWidth(
          min: horizontalSizeClass == .compact ? 0 : 280,
          ideal: 360
        )
    } detail: {
      detailColumn
    }
    .navigationSplitViewStyle(.balanced)
    .onChange(of: library.storage.linkedFolder?.id) { _, newFolderID in
      resetBrowsingState()
      preferredCompactColumn = newFolderID == nil ? .sidebar : .content
    }
    .onChange(of: horizontalSizeClass) { _, newValue in
      thumbnailSize = newValue == .compact ? 96 : 112
      if newValue == .regular {
        isInspectorPresented = false
        columnVisibility = .automatic
        compactNavigationPath = []
      } else if let selectedImageID {
        compactNavigationPath = [selectedImageID]
      }
    }
    .onAppear {
      thumbnailSize = horizontalSizeClass == .compact ? 96 : 112
      preferredCompactColumn =
        library.storage.linkedFolder == nil ? .sidebar : .content
    }
    .fileImporter(
      isPresented: $isFolderImporterPresented,
      allowedContentTypes: [.folder],
      allowsMultipleSelection: false
    ) { result in
      if case .success(let urls) = result, let url = urls.first {
        linkImportedFolder(url)
      }
    }
  }

  private var librarySidebar: some View {
    List {
      Section("Library") {
        if let folder = library.storage.linkedFolder {
          Button {
            preferredCompactColumn = .content
          } label: {
            Label(
              folder.displayName,
              systemImage: folder.isAvailable ? "folder" : "folder.badge.questionmark"
            )
          }
          .accessibilityLabel("Open \(folder.displayName) photos")
        } else {
          ContentUnavailableView(
            "No folder linked",
            systemImage: "folder.badge.plus",
            description: Text("Link a folder from Files.")
          )
        }
      }
    }
    .navigationTitle("Microfiche")
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button("Link", systemImage: "folder.badge.plus") {
          folderLinkIntent = .link
          isFolderImporterPresented = true
        }
        .disabled(library.storage.linkedFolder != nil)
      }
      if library.storage.linkedFolder != nil {
        ToolbarItem(placement: .automatic) {
          Button("Replace", systemImage: "arrow.triangle.2.circlepath") {
            folderLinkIntent = .replace
            isFolderImporterPresented = true
          }
        }
      }
    }
  }

  @ViewBuilder
  private var gridColumn: some View {
    if library.storage.resolvedFolderURL == nil {
      ContentUnavailableView(
        "Link a folder",
        systemImage: "photo.on.rectangle.angled",
        description: Text("Browse photos where they already live.")
      )
    } else if library.isScanning {
      ProgressView("Indexing photos…")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else if library.images.isEmpty {
      ContentUnavailableView(
        "No images yet",
        systemImage: "photo",
        description: Text("This folder has no supported photos.")
      )
    } else if horizontalSizeClass == .compact {
      NavigationStack(path: $compactNavigationPath) {
        photoGrid
          .navigationDestination(for: UUID.self) { imageID in
            if let file = library.images.first(where: { $0.id == imageID }) {
              imageDetailScreen(for: file)
            } else {
              ContentUnavailableView("Image unavailable", systemImage: "photo")
            }
          }
      }
    } else {
      photoGrid
    }
  }

  private var photoGrid: some View {
    IPadGridView(
      images: library.images,
      selectedImageID: $selectedImageID,
      thumbnailSize: thumbnailSize,
      onOpenDetail: openPhotoDetail
    )
    .navigationTitle(library.storage.linkedFolder?.displayName ?? "Photos")
    .toolbar {
      ToolbarItemGroup(placement: .principal) {
        Slider(value: $thumbnailSize, in: 72 ... 160, step: 4)
          .frame(maxWidth: horizontalSizeClass == .compact ? 140 : 180)
      }
      if horizontalSizeClass == .regular {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            isInspectorPresented = true
          } label: {
            Label("Info", systemImage: "info.circle")
          }
          .disabled(selectedImage == nil)
        }
      }
    }
  }

  @ViewBuilder
  private var detailColumn: some View {
    if horizontalSizeClass == .regular, let selectedImage {
      imageDetailScreen(for: selectedImage)
    } else {
      ContentUnavailableView(
        "Select a photo",
        systemImage: "photo",
        description: Text(
          horizontalSizeClass == .compact
            ? "Choose a photo from the grid."
            : "The inner display shows the grid beside the photo."
        )
      )
    }
  }

  private func imageDetailScreen(for file: ImageFile) -> some View {
    IPadImageDetailView(file: file)
      .modifier(
        DuoInspectorPresentation(
          horizontalSizeClass: horizontalSizeClass,
          isInspectorPresented: $isInspectorPresented,
          selectedImage: file
        )
      )
      .toolbar {
        if horizontalSizeClass == .compact {
          ToolbarItem(placement: .topBarTrailing) {
            Button {
              isInspectorPresented = true
            } label: {
              Label("Info", systemImage: "info.circle")
            }
          }
        }
      }
      .sheet(isPresented: compactInspectorSheetBinding) {
        NavigationStack {
          IPadInspectorView(file: file)
            .navigationTitle("Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
              ToolbarItem(placement: .confirmationAction) {
                Button("Done") { isInspectorPresented = false }
              }
            }
        }
        .presentationDetents([.medium, .large])
      }
  }

  private var compactInspectorSheetBinding: Binding<Bool> {
    Binding(
      get: { horizontalSizeClass == .compact && isInspectorPresented },
      set: { isInspectorPresented = $0 }
    )
  }

  private func openPhotoDetail(_ id: UUID) {
    selectedImageID = id
    if horizontalSizeClass == .compact {
      compactNavigationPath.append(id)
    }
  }

  private func resetBrowsingState() {
    selectedImageID = nil
    compactNavigationPath = []
  }

  private func linkImportedFolder(_ url: URL) {
    let accessed = url.startAccessingSecurityScopedResource()
    defer {
      if accessed { url.stopAccessingSecurityScopedResource() }
    }
    _ = folderLinkIntent
    library.adoptLinkedFolder(url)
  }
}

private struct DuoInspectorPresentation: ViewModifier {
  let horizontalSizeClass: UserInterfaceSizeClass?
  @Binding var isInspectorPresented: Bool
  let selectedImage: ImageFile

  func body(content: Content) -> some View {
    if horizontalSizeClass == .regular {
      content
        .inspector(isPresented: $isInspectorPresented) {
          IPadInspectorView(file: selectedImage)
            .inspectorColumnWidth(min: 260, ideal: 300, max: 340)
        }
    } else {
      content
    }
  }
}