import Combine
import Foundation
import MicroficheCore

@MainActor
final class IPadLibraryModel: ObservableObject {
  @Published private(set) var images: [ImageFile] = []
  @Published private(set) var isScanning = false

  let storage = IPadLibraryStorage.shared

  private var storageObservation: AnyCancellable?

  init() {
    storageObservation = storage.$linkedFolder
      .receive(on: RunLoop.main)
      .sink { [weak self] _ in
        Task { await self?.rescan() }
      }
    Task { await rescan() }
  }

  func rescan() async {
    isScanning = true
    defer { isScanning = false }

    guard let root = storage.resolvedFolderURL else {
      images = []
      return
    }

    let entries = LibraryIndexScanner.scan(root: root)
    let sorted = entries
      .map(\.imageFile)
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    images = sorted
  }

  func adoptLinkedFolder(_ url: URL) {
    do {
      try storage.setLinkedFolder(url)
    } catch {
      print("Unable to link folder: \(error)")
    }
  }
}