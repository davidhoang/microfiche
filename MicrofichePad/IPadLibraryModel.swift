import Combine
import Foundation
import MicroficheCore

@MainActor
final class IPadLibraryModel: ObservableObject {
  @Published private(set) var images: [ImageFile] = []
  @Published private(set) var isScanning: Bool

  let storage = IPadLibraryStorage.shared

  private var storageObservation: AnyCancellable?
  private var indexedFolderID: UUID?

  init() {
    isScanning = storage.resolvedFolderURL != nil
    storageObservation = storage.$linkedFolder
      .removeDuplicates()
      .receive(on: RunLoop.main)
      .sink { [weak self] _ in
        Task { await self?.rescan() }
      }
  }

  func rescan() async {
    guard let root = storage.resolvedFolderURL else {
      images = []
      indexedFolderID = nil
      isScanning = false
      return
    }

    let folderID = storage.linkedFolder?.id
    let shouldShowSpinner = images.isEmpty || indexedFolderID != folderID
    if shouldShowSpinner {
      isScanning = true
    }
    defer {
      if shouldShowSpinner {
        isScanning = false
      }
    }

    let entries = await Task.detached(priority: .userInitiated) {
      LibraryIndexScanner.scan(root: root)
    }.value

    let sorted = entries
      .map(\.imageFile)
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    images = sorted
    indexedFolderID = folderID
  }

  func adoptLinkedFolder(_ url: URL) {
    do {
      try storage.setLinkedFolder(url)
    } catch {
      print("Unable to link folder: \(error)")
    }
  }
}