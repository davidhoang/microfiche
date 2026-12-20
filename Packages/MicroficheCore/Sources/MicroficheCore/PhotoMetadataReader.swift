import Foundation
import ImageIO

public struct PhotoTechnicalMetadata: Equatable, Sendable {
  public let dimensions: String?
  public let captured: String?
  public let camera: String?
  public let lens: String?
  public let iso: String?
  public let aperture: String?
  public let shutterSpeed: String?

  public init(
    dimensions: String?,
    captured: String?,
    camera: String?,
    lens: String?,
    iso: String?,
    aperture: String?,
    shutterSpeed: String?
  ) {
    self.dimensions = dimensions
    self.captured = captured
    self.camera = camera
    self.lens = lens
    self.iso = iso
    self.aperture = aperture
    self.shutterSpeed = shutterSpeed
  }

  public var rows: [(String, String)] {
    [
      ("Dimensions", dimensions),
      ("Captured", captured),
      ("Camera", camera),
      ("Lens", lens),
      ("ISO", iso),
      ("Aperture", aperture),
      ("Shutter", shutterSpeed),
    ].compactMap { label, value in
      value.map { (label, $0) }
    }
  }
}

public enum PhotoMetadataReader {
  public static func read(from url: URL) -> PhotoTechnicalMetadata? {
    guard FileManager.default.fileExists(atPath: url.path),
      let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
    else {
      return nil
    }

    let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
    let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]

    let width = number(properties[kCGImagePropertyPixelWidth])?.intValue
    let height = number(properties[kCGImagePropertyPixelHeight])?.intValue
    let dimensions = width.flatMap { width in
      height.map { "\(width) × \($0)" }
    }

    let make = string(tiff[kCGImagePropertyTIFFMake])
    let model = string(tiff[kCGImagePropertyTIFFModel])
    let camera = [make, model]
      .compactMap { $0 }
      .filter { !$0.isEmpty }
      .joined(separator: " ")
      .nilIfEmpty

    let isoValue: NSNumber? = {
      if let ratings = exif[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber] {
        return ratings.first
      }
      return nil
    }()

    let aperture = number(exif[kCGImagePropertyExifFNumber])
      .map { String(format: "ƒ/%.1f", $0.doubleValue) }
    let shutterSpeed = number(exif[kCGImagePropertyExifExposureTime])
      .map(formatExposureTime)

    return PhotoTechnicalMetadata(
      dimensions: dimensions,
      captured: string(exif[kCGImagePropertyExifDateTimeOriginal]),
      camera: camera,
      lens: string(exif[kCGImagePropertyExifLensModel]),
      iso: isoValue.map { $0.stringValue },
      aperture: aperture,
      shutterSpeed: shutterSpeed
    )
  }

  private static func string(_ value: Any?) -> String? {
    if let value = value as? String { return value.nilIfEmpty }
    return nil
  }

  private static func number(_ value: Any?) -> NSNumber? {
    value as? NSNumber
  }

  private static func formatExposureTime(_ value: NSNumber) -> String {
    let seconds = value.doubleValue
    guard seconds > 0 else { return value.stringValue }
    if seconds >= 1 { return String(format: "%.1f s", seconds) }
    return "1/\(Int((1 / seconds).rounded())) s"
  }
}

private extension String {
  var nilIfEmpty: String? { isEmpty ? nil : self }
}