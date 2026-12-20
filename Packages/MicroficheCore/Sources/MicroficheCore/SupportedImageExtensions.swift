import Foundation

public enum SupportedImageExtensions {
  public static let all: Set<String> = [
    "jpg", "jpeg", "png", "pdf", "svg", "gif", "tiff",
  ]

  public static func contains(_ url: URL) -> Bool {
    all.contains(url.pathExtension.lowercased())
  }
}