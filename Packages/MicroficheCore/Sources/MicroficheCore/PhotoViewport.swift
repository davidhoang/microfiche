import Foundation

/// Fit / 100% photo inspection matching the Mac detail view's `ImageViewport`,
/// extended with pinch magnification and double-tap zoom for touch.
///
/// Scales are points per image pixel. Fit never enlarges an image beyond one
/// image pixel per display pixel; 100% maps one image pixel to one display pixel.
public struct PhotoViewport: Equatable, Sendable {
  public enum Mode: Equatable, Sendable {
    case fit
    case actualSize
    case custom
  }

  /// Largest magnification, relative to 100%.
  public static let maximumMagnification: CGFloat = 4

  public private(set) var mode: Mode = .fit
  public private(set) var offset: CGSize = .zero
  private var customScale: CGFloat = 0

  public init() {}

  public static func fitScale(pixels: CGSize, viewport: CGSize, displayScale: CGFloat) -> CGFloat {
    guard pixels.width > 0, pixels.height > 0,
      viewport.width > 0, viewport.height > 0,
      displayScale > 0
    else { return 0 }
    return min(1 / displayScale, viewport.width / pixels.width, viewport.height / pixels.height)
  }

  public static func actualScale(displayScale: CGFloat) -> CGFloat {
    displayScale > 0 ? 1 / displayScale : 0
  }

  public static func maximumScale(pixels: CGSize, viewport: CGSize, displayScale: CGFloat) -> CGFloat {
    max(
      fitScale(pixels: pixels, viewport: viewport, displayScale: displayScale),
      actualScale(displayScale: displayScale)
    ) * maximumMagnification
  }

  public func scale(pixels: CGSize, viewport: CGSize, displayScale: CGFloat) -> CGFloat {
    let fit = Self.fitScale(pixels: pixels, viewport: viewport, displayScale: displayScale)
    guard fit > 0 else { return 0 }
    switch mode {
    case .fit:
      return fit
    case .actualSize:
      return Self.actualScale(displayScale: displayScale)
    case .custom:
      let maximum = Self.maximumScale(pixels: pixels, viewport: viewport, displayScale: displayScale)
      return min(max(customScale, fit), maximum)
    }
  }

  public func imageSize(pixels: CGSize, viewport: CGSize, displayScale: CGFloat) -> CGSize {
    let scale = scale(pixels: pixels, viewport: viewport, displayScale: displayScale)
    return CGSize(width: pixels.width * scale, height: pixels.height * scale)
  }

  public func canPan(image: CGSize, viewport: CGSize) -> Bool {
    image.width > viewport.width + 0.5 || image.height > viewport.height + 0.5
  }

  /// Selecting Fit or 100% recenters the image, as on Mac.
  public mutating func select(_ mode: Mode) {
    guard mode != .custom else { return }
    self.mode = mode
    offset = .zero
  }

  /// Double tap zooms from Fit to 100%, or to twice Fit when 100% would not
  /// enlarge the image, and returns to Fit from any zoomed state.
  public mutating func toggleZoom(pixels: CGSize, viewport: CGSize, displayScale: CGFloat) {
    guard mode == .fit else {
      select(.fit)
      return
    }
    let fit = Self.fitScale(pixels: pixels, viewport: viewport, displayScale: displayScale)
    guard fit > 0 else { return }
    let actual = Self.actualScale(displayScale: displayScale)
    if actual > fit * 1.01 {
      select(.actualSize)
    } else {
      let maximum = Self.maximumScale(pixels: pixels, viewport: viewport, displayScale: displayScale)
      mode = .custom
      customScale = min(fit * 2, maximum)
      offset = .zero
    }
  }

  /// Pinch magnification relative to the scale when the gesture began.
  /// The visible center stays in place, and the result snaps to Fit or 100%
  /// when it lands within 1% of either.
  public mutating func magnify(
    from baseScale: CGFloat,
    by magnification: CGFloat,
    pixels: CGSize,
    viewport: CGSize,
    displayScale: CGFloat
  ) {
    let fit = Self.fitScale(pixels: pixels, viewport: viewport, displayScale: displayScale)
    guard fit > 0, baseScale > 0, magnification > 0 else { return }
    let maximum = Self.maximumScale(pixels: pixels, viewport: viewport, displayScale: displayScale)
    let actual = Self.actualScale(displayScale: displayScale)
    let previous = scale(pixels: pixels, viewport: viewport, displayScale: displayScale)
    let proposed = min(max(baseScale * magnification, fit), maximum)

    if abs(proposed - fit) <= fit * 0.01 {
      select(.fit)
      return
    }

    if abs(proposed - actual) <= actual * 0.01 {
      mode = .actualSize
    } else {
      mode = .custom
      customScale = proposed
    }

    let current = scale(pixels: pixels, viewport: viewport, displayScale: displayScale)
    let ratio = previous > 0 ? current / previous : 1
    let image = CGSize(width: pixels.width * current, height: pixels.height * current)
    offset = constrainedOffset(
      CGSize(width: offset.width * ratio, height: offset.height * ratio),
      image: image,
      viewport: viewport
    )
  }

  public func constrainedOffset(_ proposed: CGSize, image: CGSize, viewport: CGSize) -> CGSize {
    let limitX = max(0, (image.width - viewport.width) / 2)
    let limitY = max(0, (image.height - viewport.height) / 2)
    return CGSize(
      width: min(limitX, max(-limitX, proposed.width)),
      height: min(limitY, max(-limitY, proposed.height))
    )
  }

  public mutating func pan(by translation: CGSize, image: CGSize, viewport: CGSize) {
    let start = constrainedOffset(offset, image: image, viewport: viewport)
    offset = constrainedOffset(
      CGSize(width: start.width + translation.width, height: start.height + translation.height),
      image: image,
      viewport: viewport
    )
  }

  public mutating func constrain(image: CGSize, viewport: CGSize) {
    offset = constrainedOffset(offset, image: image, viewport: viewport)
  }
}
