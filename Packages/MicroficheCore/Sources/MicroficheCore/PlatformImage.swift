import CoreGraphics
import Foundation
import ImageIO

#if canImport(AppKit)
import AppKit
public typealias PlatformImage = NSImage
#elseif canImport(UIKit)
import UIKit
public typealias PlatformImage = UIImage
#endif

public enum PlatformImageFactory {
  /// Downsampled thumbnail without loading the full image into memory.
  public static func thumbnail(from url: URL, maxPixelSize: CGFloat) -> PlatformImage? {
    orientedCGImage(from: url, maxPixelSize: maxPixelSize).map(platformImage(cgImage:))
  }

  /// Full-resolution load that respects EXIF orientation.
  public static func load(from url: URL) -> PlatformImage? {
    orientedCGImage(from: url, maxPixelSize: 16_384).map(platformImage(cgImage:))
  }

  public static func load(from url: URL) async -> PlatformImage? {
    await Task.detached(priority: .userInitiated) {
      load(from: url)
    }.value
  }

  private static func orientedCGImage(from url: URL, maxPixelSize: CGFloat) -> CGImage? {
    guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, nil) else {
      return nil
    }

    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
      kCGImageSourceShouldCache: false,
    ]

    return CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary)
  }

  private static func platformImage(cgImage: CGImage) -> PlatformImage {
    #if canImport(AppKit)
    let width = CGFloat(cgImage.width)
    let height = CGFloat(cgImage.height)
    return NSImage(cgImage: cgImage, size: NSSize(width: width, height: height))
    #elseif canImport(UIKit)
    return UIImage(cgImage: cgImage)
    #endif
  }
}

#if canImport(SwiftUI)
import SwiftUI

extension Image {
  @MainActor
  public init(platformImage: PlatformImage) {
    #if canImport(AppKit)
    self.init(nsImage: platformImage)
    #elseif canImport(UIKit)
    self.init(uiImage: platformImage)
    #endif
  }
}
#endif