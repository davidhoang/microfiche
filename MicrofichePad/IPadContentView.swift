import MicroficheCore
import SwiftUI
import UniformTypeIdentifiers

private enum FolderLinkIntent {
  case link
  case replace
}

struct IPadContentView: View {
  @EnvironmentObject private var library: MobileLibraryModel
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  @State private var selectedImageID: UUID?
  @State private var navigationPath: [UUID] = []
  @State private var isInspectorColumnPresented = true
  @State private var isInspectorSheetPresented = false
  @State private var isFolderImporterPresented = false
  @State private var folderLinkIntent: FolderLinkIntent = .link
  @State private var thumbnailSize: CGFloat = 120

  private var selectedImage: ImageFile? {
    guard let selectedImageID else { return nil }
    return library.images.first { $0.id == selectedImageID }
  }

  var body: some View {
    NavigationSplitView {
      sidebar
    } detail: {
      detailColumn
    }
    .navigationSplitViewStyle(.balanced)
    .onChange(of: library.storage.linkedFolder?.id) { _, _ in
      resetBrowsingState()
    }
    .onChange(of: horizontalSizeClass) { _, newValue in
      if newValue == .regular {
        isInspectorSheetPresented = false
      }
    }
    .fileImporter(
      isPresented: $isFolderImporterPresented,
      allowedContentTypes: [.folder],
      allowsMultipleSelection: false
    ) { result in
      switch result {
      case .success(let urls):
        guard let url = urls.first else { return }
        linkImportedFolder(url)
      case .failure:
        break
      }
    }
  }

  private var sidebar: some View {
    List {
      Section("Library") {
        if let folder = library.storage.linkedFolder {
          Label(folder.displayName, systemImage: folder.isAvailable ? "folder" : "folder.badge.questionmark")
            .accessibilityLabel("Linked folder \(folder.displayName)")
        } else {
          ContentUnavailableView(
            "No folder linked",
            systemImage: "folder.badge.plus",
            description: Text("Choose a folder from Files to browse photos in place.")
          )
        }
      }

    }
    .navigationTitle("Microfiche")
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button("Link Folder", systemImage: "folder.badge.plus") {
          folderLinkIntent = .link
          isFolderImporterPresented = true
        }
        .disabled(library.storage.linkedFolder != nil)
      }
      if library.storage.linkedFolder != nil {
        ToolbarItem(placement: .automatic) {
          Button("Replace Folder", systemImage: "arrow.triangle.2.circlepath") {
            folderLinkIntent = .replace
            isFolderImporterPresented = true
          }
        }
      }
    }
  }

  @ViewBuilder
  private var detailColumn: some View {
    if library.storage.resolvedFolderURL == nil {
      ContentUnavailableView(
        "Link a folder",
        systemImage: "photo.on.rectangle.angled",
        description: Text("Microfiche reads your photos where they already live.")
      )
    } else if library.isScanning {
      ProgressView("Indexing photos…")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else if library.images.isEmpty {
      ContentUnavailableView(
        "No images yet",
        systemImage: "photo",
        description: Text("This folder does not contain supported image types.")
      )
    } else {
      NavigationStack(path: $navigationPath) {
        IPadGridView(
          images: library.images,
          selectedImageID: $selectedImageID,
          thumbnailSize: thumbnailSize,
          onOpenDetail: { id in
            navigationPath.append(id)
          }
        )
        .navigationTitle(library.storage.linkedFolder?.displayName ?? "Library")
        .navigationDestination(for: UUID.self) { imageID in
          if let file = library.images.first(where: { $0.id == imageID }) {
            IPadImageDetailView(file: file)
          } else {
            ContentUnavailableView("Image unavailable", systemImage: "photo")
          }
        }
        .toolbar {
          ToolbarItemGroup(placement: .principal) {
            Slider(value: $thumbnailSize, in: 80 ... 180, step: 4)
              .frame(maxWidth: 200)
          }
          ToolbarItem(placement: .topBarTrailing) {
            Button {
              toggleInspector()
            } label: {
              Label("Info", systemImage: "sidebar.right")
            }
          }
        }
        .modifier(
          IPadInspectorPresentation(
            horizontalSizeClass: horizontalSizeClass,
            isInspectorColumnPresented: $isInspectorColumnPresented,
            selectedImage: selectedImage
          )
        )
        .sheet(isPresented: compactInspectorSheetBinding) {
          NavigationStack {
            IPadInspectorView(file: selectedImage)
              .navigationTitle("Info")
              .navigationBarTitleDisplayMode(.inline)
              .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                  Button("Done") {
                    isInspectorSheetPresented = false
                  }
                }
              }
          }
          .presentationDetents([.medium, .large])
        }
      }
    }
  }

  private var compactInspectorSheetBinding: Binding<Bool> {
    Binding(
      get: {
        horizontalSizeClass == .compact && isInspectorSheetPresented
      },
      set: { isInspectorSheetPresented = $0 }
    )
  }

  private func toggleInspector() {
    if horizontalSizeClass == .compact {
      isInspectorSheetPresented.toggle()
    } else {
      isInspectorColumnPresented.toggle()
    }
  }

  private func resetBrowsingState() {
    selectedImageID = nil
    navigationPath = []
  }

  private func linkImportedFolder(_ url: URL) {
    let accessed = url.startAccessingSecurityScopedResource()
    defer {
      if accessed {
        url.stopAccessingSecurityScopedResource()
      }
    }
    _ = folderLinkIntent
    library.adoptLinkedFolder(url)
  }
}