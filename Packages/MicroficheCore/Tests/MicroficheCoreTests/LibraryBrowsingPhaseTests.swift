import Foundation
import MicroficheCore
import XCTest

final class LibraryBrowsingPhaseTests: XCTestCase {
  private func folder(available: Bool) -> LinkedLibraryFolder {
    LinkedLibraryFolder(
      id: UUID(),
      name: "Scans",
      originalPath: "/private/var/mobile/Scans",
      addedAt: Date(timeIntervalSince1970: 0),
      resolvedURL: available ? URL(fileURLWithPath: "/private/var/mobile/Scans 2") : nil
    )
  }

  func testNoFolderAskedToLinkOne() {
    XCTAssertEqual(
      LibraryBrowsingPhase.resolve(linkedFolder: nil, isScanning: false, imageCount: 0),
      .noFolder
    )
    XCTAssertEqual(
      LibraryBrowsingPhase.resolve(linkedFolder: nil, isScanning: true, imageCount: 3),
      .noFolder
    )
  }

  func testUnavailableFolderOffersRecoveryInsteadOfLinkPrompt() {
    XCTAssertEqual(
      LibraryBrowsingPhase.resolve(linkedFolder: folder(available: false), isScanning: false, imageCount: 0),
      .unavailable(folderName: "Scans")
    )
  }

  func testIndexingEmptyAndReadyTransitions() {
    let linked = folder(available: true)
    let sequence: [(Bool, Int, LibraryBrowsingPhase)] = [
      (true, 0, .indexing),
      (false, 0, .empty),
      (true, 0, .indexing),
      (false, 4, .ready),
      (true, 4, .ready),
      (false, 0, .empty),
    ]
    for _ in 0..<2 {
      for (isScanning, count, expected) in sequence {
        XCTAssertEqual(
          LibraryBrowsingPhase.resolve(linkedFolder: linked, isScanning: isScanning, imageCount: count),
          expected
        )
      }
    }
  }
}
