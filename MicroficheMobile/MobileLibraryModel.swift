import Combine
import Foundation
import MicroficheCore

@MainActor
final class MobileLibraryModel: ObservableObject {
  @Published private(set) var images: [ImageFile] = []
  @Published private(set) var isScanning: Bool

  let storage: IPadLibraryStorage

  private var storageObservation: AnyCancellable?
  private var storageChangeForwarding: AnyCancellable?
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
    // Views read folder availability through `storage`, so republish its
    // changes; otherwise a status change would wait for the next rescan.
    storageChangeForwarding = storage.objectWillChange
      .sink { [weak self] _ in
        self?.objectWillChange.send()
      }
  }

  var browsingPhase: LibraryBrowsingPhase {
    LibraryBrowsingPhase.resolve(
      linkedFolder: storage.linkedFolder,
      isScanning: isScanning,
      imageCount: images.count
    )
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

  /// Links a folder returned by the Files picker, replacing any current folder.
  func linkImportedFolder(_ url: URL) {
    let accessed = url.startAccessingSecurityScopedResource()
    defer {
      if accessed {
        url.stopAccessingSecurityScopedResource()
      }
    }
    adoptLinkedFolder(url)
  }

  func adoptLinkedFolder(_ url: URL) {
    do {
      try storage.setLinkedFolder(url)
    } catch {
      print("Unable to link folder: \(error)")
    }
  }

  /// Unlinks the folder without touching any files, like Remove Folder on Mac.
  func removeLinkedFolder() {
    storage.clearLinkedFolder()
  }

  /// Re-resolves an unavailable folder, like Try Again on Mac.
  func retryLinkedFolder() {
    storage.refreshLocation(saveAfterRefresh: true)
  }
}

typealias IPadLibraryModel = MobileLibraryModel
