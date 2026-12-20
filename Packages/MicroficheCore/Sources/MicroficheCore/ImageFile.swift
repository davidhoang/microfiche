import Foundation

public struct ImageFile: Identifiable, Equatable, Hashable, Sendable {
  public let id: UUID
  public let url: URL
  public var name: String { url.lastPathComponent }

  public init(url: URL) {
    let normalizedURL = url.standardizedFileURL
    self.url = normalizedURL
    self.id = ImageIdentity.stableID(for: normalizedURL)
  }
}