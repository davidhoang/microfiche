import Foundation

/// What the library canvas shows for the linked folder on iPad and iPhone.
///
/// Mirrors the Mac canvas states: link a folder, recover an unavailable location,
/// index, report an empty folder, or browse.
public enum LibraryBrowsingPhase: Equatable, Sendable {
  case noFolder
  case unavailable(folderName: String)
  case indexing
  case empty
  case ready

  public static func resolve(
    linkedFolder: LinkedLibraryFolder?,
    isScanning: Bool,
    imageCount: Int
  ) -> LibraryBrowsingPhase {
    guard let linkedFolder else { return .noFolder }
    guard linkedFolder.isAvailable else {
      return .unavailable(folderName: linkedFolder.displayName)
    }
    // A rescan of the same folder keeps the grid visible instead of
    // replacing it with a spinner.
    if imageCount > 0 { return .ready }
    return isScanning ? .indexing : .empty
  }
}
