import Foundation
import MicroficheCore
import XCTest

final class PhotoViewportTests: XCTestCase {
  private let canvas = CGSize(width: 800, height: 600)
  private let landscape = CGSize(width: 3200, height: 1600)
  private let small = CGSize(width: 100, height: 50)

  func testFitMatchesMacForLandscapePortraitSmallAndEmptyViewports() {
    let viewport = PhotoViewport()
    XCTAssertEqual(
      viewport.imageSize(pixels: landscape, viewport: canvas, displayScale: 2),
      CGSize(width: 800, height: 400)
    )
    XCTAssertEqual(
      viewport.imageSize(pixels: CGSize(width: 1600, height: 3200), viewport: canvas, displayScale: 2),
      CGSize(width: 300, height: 600)
    )
    XCTAssertEqual(
      viewport.imageSize(pixels: small, viewport: canvas, displayScale: 2),
      CGSize(width: 50, height: 25)
    )
    XCTAssertEqual(viewport.imageSize(pixels: landscape, viewport: .zero, displayScale: 2), .zero)
    XCTAssertEqual(viewport.imageSize(pixels: landscape, viewport: canvas, displayScale: 0), .zero)
  }

  func testActualSizeUsesDisplayPixelsAtEveryScreenScale() {
    var viewport = PhotoViewport()
    viewport.select(.actualSize)
    for scale in [CGFloat(1), CGFloat(2), CGFloat(3)] {
      let size = viewport.imageSize(pixels: landscape, viewport: canvas, displayScale: scale)
      XCTAssertEqual(size.width, 3200 / scale, accuracy: 0.001)
      XCTAssertEqual(size.height, 1600 / scale, accuracy: 0.001)
    }
  }

  func testDoubleTapTogglesFitAndActualSizeRepeatedly() {
    var viewport = PhotoViewport()
    for _ in 0..<2 {
      viewport.toggleZoom(pixels: landscape, viewport: canvas, displayScale: 2)
      XCTAssertEqual(viewport.mode, .actualSize)
      XCTAssertEqual(viewport.scale(pixels: landscape, viewport: canvas, displayScale: 2), 0.5)
      viewport.pan(by: CGSize(width: 50, height: 20), image: CGSize(width: 1600, height: 800), viewport: canvas)
      XCTAssertEqual(viewport.offset, CGSize(width: 50, height: 20))

      viewport.toggleZoom(pixels: landscape, viewport: canvas, displayScale: 2)
      XCTAssertEqual(viewport.mode, .fit)
      XCTAssertEqual(viewport.offset, .zero)
    }
  }

  func testDoubleTapZoomsSmallImagesThatOneHundredPercentWouldNotEnlarge() {
    var viewport = PhotoViewport()
    for _ in 0..<2 {
      viewport.toggleZoom(pixels: small, viewport: canvas, displayScale: 2)
      XCTAssertEqual(viewport.mode, .custom)
      XCTAssertEqual(
        viewport.imageSize(pixels: small, viewport: canvas, displayScale: 2),
        CGSize(width: 100, height: 50)
      )
      viewport.toggleZoom(pixels: small, viewport: canvas, displayScale: 2)
      XCTAssertEqual(viewport.mode, .fit)
      XCTAssertEqual(
        viewport.imageSize(pixels: small, viewport: canvas, displayScale: 2),
        CGSize(width: 50, height: 25)
      )
    }
  }

  func testPinchClampsBetweenFitAndMaximumAndSnapsToNamedModes() {
    var viewport = PhotoViewport()
    let fit = PhotoViewport.fitScale(pixels: landscape, viewport: canvas, displayScale: 2)
    XCTAssertEqual(fit, 0.25)

    viewport.magnify(from: fit, by: 1.5, pixels: landscape, viewport: canvas, displayScale: 2)
    XCTAssertEqual(viewport.mode, .custom)
    XCTAssertEqual(viewport.scale(pixels: landscape, viewport: canvas, displayScale: 2), 0.375)

    viewport.magnify(from: fit, by: 2, pixels: landscape, viewport: canvas, displayScale: 2)
    XCTAssertEqual(viewport.mode, .actualSize)

    viewport.magnify(from: fit, by: 100, pixels: landscape, viewport: canvas, displayScale: 2)
    XCTAssertEqual(viewport.mode, .custom)
    XCTAssertEqual(viewport.scale(pixels: landscape, viewport: canvas, displayScale: 2), 2)

    viewport.magnify(from: 2, by: 0.01, pixels: landscape, viewport: canvas, displayScale: 2)
    XCTAssertEqual(viewport.mode, .fit)
    XCTAssertEqual(viewport.offset, .zero)

    viewport.magnify(from: fit, by: 0, pixels: landscape, viewport: canvas, displayScale: 2)
    XCTAssertEqual(viewport.mode, .fit)
  }

  func testPinchKeepsTheVisibleCenterAndReclampsTwice() {
    var viewport = PhotoViewport()
    for _ in 0..<2 {
      viewport.select(.actualSize)
      viewport.pan(by: CGSize(width: 200, height: 50), image: CGSize(width: 1600, height: 800), viewport: canvas)
      XCTAssertEqual(viewport.offset, CGSize(width: 200, height: 50))

      viewport.magnify(from: 0.5, by: 2, pixels: landscape, viewport: canvas, displayScale: 2)
      XCTAssertEqual(viewport.mode, .custom)
      XCTAssertEqual(viewport.offset, CGSize(width: 400, height: 100))

      viewport.magnify(from: 1, by: 0.5, pixels: landscape, viewport: canvas, displayScale: 2)
      XCTAssertEqual(viewport.mode, .actualSize)
      XCTAssertEqual(viewport.offset, CGSize(width: 200, height: 50))

      viewport.select(.fit)
      XCTAssertEqual(viewport.offset, .zero)
    }
  }

  func testRepeatedPansClampToEveryEdgeAndFitCannotPan() {
    var viewport = PhotoViewport()
    let image = CGSize(width: 1600, height: 800)
    for _ in 0..<2 {
      viewport.select(.actualSize)
      XCTAssertTrue(viewport.canPan(image: image, viewport: canvas))
      viewport.pan(by: CGSize(width: 90, height: -40), image: image, viewport: canvas)
      XCTAssertEqual(viewport.offset, CGSize(width: 90, height: -40))
      viewport.pan(by: CGSize(width: 10000, height: 10000), image: image, viewport: canvas)
      XCTAssertEqual(viewport.offset, CGSize(width: 400, height: 100))
      viewport.pan(by: CGSize(width: -10000, height: -10000), image: image, viewport: canvas)
      XCTAssertEqual(viewport.offset, CGSize(width: -400, height: -100))

      viewport.select(.fit)
      let fitted = viewport.imageSize(pixels: landscape, viewport: canvas, displayScale: 2)
      XCTAssertFalse(viewport.canPan(image: fitted, viewport: canvas))
      viewport.pan(by: CGSize(width: 90, height: 50), image: fitted, viewport: canvas)
      XCTAssertEqual(viewport.offset, .zero)
    }
  }

  func testResizeReclampsWithoutStaleOffsets() {
    var viewport = PhotoViewport()
    viewport.select(.actualSize)
    viewport.pan(by: CGSize(width: 1000, height: -1000), image: CGSize(width: 1600, height: 800), viewport: canvas)
    viewport.constrain(image: CGSize(width: 1600, height: 800), viewport: CGSize(width: 1500, height: 900))
    XCTAssertEqual(viewport.offset, CGSize(width: 50, height: 0))
    viewport.constrain(image: CGSize(width: 800, height: 400), viewport: CGSize(width: 1500, height: 900))
    XCTAssertEqual(viewport.offset, .zero)
  }

  func testSelectingCustomIsIgnored() {
    var viewport = PhotoViewport()
    viewport.select(.custom)
    XCTAssertEqual(viewport.mode, .fit)
  }
}
