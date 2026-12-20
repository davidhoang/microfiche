import Foundation

public enum SupportedImageExtensions {
  #if os(iOS)
  /// ImageIO-backed decode on iPad; SVG/PDF remain macOS-only for now.
  public static let all: Set<String> = [
    "jpg", "jpeg", "png", "gif", "tiff", "heic", "heif",
  ]
  #else
  public static let all: Set<String> = [
    "jpg", "jpeg", "png", "pdf", "svg", "gif", "tiff",
  ]
  #endif

  public static func contains(_ url: URL) -> Bool {
    all.contains(url.pathExtension.lowercased())
  }
}