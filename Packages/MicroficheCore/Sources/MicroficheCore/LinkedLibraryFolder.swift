import Foundation

public struct LinkedLibraryFolder: Identifiable, Equatable, Sendable {
  public let id: UUID
  public let name: String
  public let originalPath: String
  public let addedAt: Date
  public let resolvedURL: URL?

  public var isAvailable: Bool { resolvedURL != nil }

  public init(
    id: UUID,
    name: String,
    originalPath: String,
    addedAt: Date,
    resolvedURL: URL?
  ) {
    self.id = id
    self.name = name
    self.originalPath = originalPath
    self.addedAt = addedAt
    self.resolvedURL = resolvedURL
  }

  public var displayName: String {
    if let resolvedURL {
      let component = resolvedURL.lastPathComponent
      return component.isEmpty ? name : component
    }
    return name
  }
}