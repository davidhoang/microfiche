import MicroficheCore
import XCTest

final class PlatformImageTests: XCTestCase {
  func testStableIdentityMatchesBetweenConstructors() {
    let url = URL(fileURLWithPath: "/tmp/example/photo.JPG")
    let file = ImageFile(url: url)
    XCTAssertEqual(file.id, ImageIdentity.stableID(for: url))
  }
}