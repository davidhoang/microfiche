import Combine
import Foundation
import MicroficheCore

@MainActor
final class MobileLibraryModel: ObservableObject {
  @Published private(set) var images: [ImageFile] = []
  @Published private(set) var isScanning: Bool

  let storage: IPadLibraryStorage

  private var storageObservation: AnyCancellable?
  private var indexedFolderID: UUID?
  private var rescanGeneration = 0

  init(storage: IPadLibraryStorage) {
    self.storage = storage
    isScanning = storage.resolvedFolderURL != nil
    storageObservation = storage.$linkedFolder
      .removeDuplicates()
      .receive(on: RunLoop.main)
      .sink { [weak self] _ in
        Task { await self?.rescan() }
      }
  }

  func rescan() async {
    rescanGeneration += 1
    let generation = rescanGeneration

    guard let root = storage.resolvedFolderURL else {
      guard generation == rescanGeneration else { return }
      images = []
      indexedFolderID = nil
      isScanning = false
      return
    }

    let folderID = storage.linkedFolder?.id
    let folderChanged = indexedFolderID != folderID
    if folderChanged {
      images = []
    }
    isScanning = true

    let entries = await Task.detached(priority: .userInitiated) {
      LibraryIndexScanner.scan(root: root)
    }.value

    guard generation == rescanGeneration else { return }
    guard storage.linkedFolder?.id == folderID else { return }

    let sorted = entries
      .map(\.imageFile)
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    images = sorted
    indexedFolderID = folderID
    isScanning = false
  }

  func adoptLinkedFolder(_ url: URL) {
    do {
      try storage.setLinkedFolder(url)
    } catch {
      print("Unable to link folder: \(error)")
    }
  }
}

typealias IPadLibraryModel = MobileLibraryModel