import Combine
import Foundation

/// Security-scoped folder bookmarks for iOS. v1: at most one linked folder.
@MainActor
public final class IPadLibraryStorage: ObservableObject {
  public static let shared = IPadLibraryStorage(
    applicationSupportSubdirectory: "MicrofichePad"
  )
  public static let phoneShared = IPadLibraryStorage(
    applicationSupportSubdirectory: "MicrofichePhone"
  )

  @Published public private(set) var linkedFolder: LinkedLibraryFolder?

  private struct FolderRecord: Codable, Equatable {
    let id: UUID
    var bookmark: Data
    let name: String
    let originalPath: String
    let addedAt: Date
  }

  private let fileManager: FileManager
  private let persistenceURL: URL
  private var folderRecord: FolderRecord?
  private var activeSecurityScopedURL: URL?

  public init(
    applicationSupportSubdirectory: String = "MicrofichePad",
    persistenceURL customPersistenceURL: URL? = nil,
    fileManager: FileManager = .default
  ) {
    self.fileManager = fileManager

    let applicationSupport = fileManager.urls(
      for: .applicationSupportDirectory,
      in: .userDomainMask
    ).first!
    let libraryDirectory = applicationSupport.appendingPathComponent(
      applicationSupportSubdirectory,
      isDirectory: true
    )
    persistenceURL =
      customPersistenceURL
      ?? libraryDirectory.appendingPathComponent("library.json")

    try? fileManager.createDirectory(
      at: persistenceURL.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )

    load()
    refreshLocation(saveAfterRefresh: true)
  }

  deinit {
    if let activeSecurityScopedURL {
      activeSecurityScopedURL.stopAccessingSecurityScopedResource()
    }
  }

  public var resolvedFolderURL: URL? {
    linkedFolder?.resolvedURL
  }

  /// Replaces any existing folder with the new security-scoped selection.
  public func setLinkedFolder(_ url: URL) throws {
    let normalized = url.standardizedFileURL.resolvingSymlinksInPath()
    var isDirectory: ObjCBool = false
    guard fileManager.fileExists(atPath: normalized.path, isDirectory: &isDirectory),
      isDirectory.boolValue
    else {
      throw IPadLibraryStorageError.notAFolder
    }

    let bookmark = try normalized.bookmarkData(
      options: [],
      includingResourceValuesForKeys: nil,
      relativeTo: nil
    )

    if let oldURL = activeSecurityScopedURL {
      oldURL.stopAccessingSecurityScopedResource()
      activeSecurityScopedURL = nil
    }

    folderRecord = FolderRecord(
      id: UUID(),
      bookmark: bookmark,
      name: normalized.lastPathComponent,
      originalPath: normalized.path,
      addedAt: Date()
    )
    refreshLocation(saveAfterRefresh: true)
  }

  public func clearLinkedFolder() {
    if let oldURL = activeSecurityScopedURL {
      oldURL.stopAccessingSecurityScopedResource()
      activeSecurityScopedURL = nil
    }
    folderRecord = nil
    linkedFolder = nil
    save()
  }

  public func refreshLocation(saveAfterRefresh: Bool = false) {
    guard var record = folderRecord else {
      linkedFolder = nil
      return
    }

    var isStale = false
    guard let resolvedURL = try? URL(
      resolvingBookmarkData: record.bookmark,
      options: [],
      relativeTo: nil,
      bookmarkDataIsStale: &isStale
    ) else {
      linkedFolder = LinkedLibraryFolder(
        id: record.id,
        name: record.name,
        originalPath: record.originalPath,
        addedAt: record.addedAt,
        resolvedURL: nil
      )
      return
    }

    if let oldURL = activeSecurityScopedURL, oldURL != resolvedURL {
      oldURL.stopAccessingSecurityScopedResource()
      activeSecurityScopedURL = nil
    }

    var availableURL: URL?
    let startedAccess = resolvedURL.startAccessingSecurityScopedResource()
    if startedAccess {
      activeSecurityScopedURL = resolvedURL
    }

    if activeSecurityScopedURL == resolvedURL {
      var isDirectory: ObjCBool = false
      if fileManager.fileExists(atPath: resolvedURL.path, isDirectory: &isDirectory),
        isDirectory.boolValue
      {
        availableURL = resolvedURL
      }
    }

    if availableURL == nil, startedAccess {
      resolvedURL.stopAccessingSecurityScopedResource()
      if activeSecurityScopedURL == resolvedURL {
        activeSecurityScopedURL = nil
      }
    }

    var didRefreshBookmark = false
    if isStale,
      let availableURL,
      let refreshedBookmark = try? availableURL.bookmarkData(
        options: [],
        includingResourceValuesForKeys: nil,
        relativeTo: nil
      )
    {
      record.bookmark = refreshedBookmark
      folderRecord = record
      didRefreshBookmark = true
    }

    linkedFolder = LinkedLibraryFolder(
      id: record.id,
      name: record.name,
      originalPath: record.originalPath,
      addedAt: record.addedAt,
      resolvedURL: availableURL
    )

    if didRefreshBookmark || saveAfterRefresh {
      save()
    }
  }

  private func save() {
    do {
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
      let data = try encoder.encode(folderRecord)
      try data.write(to: persistenceURL, options: .atomic)
    } catch {
      print("Unable to save iPad library location: \(error)")
    }
  }

  private func load() {
    guard fileManager.fileExists(atPath: persistenceURL.path) else { return }
    do {
      folderRecord = try JSONDecoder().decode(
        FolderRecord.self,
        from: Data(contentsOf: persistenceURL)
      )
    } catch {
      print("Unable to load iPad library location: \(error)")
    }
  }
}

public enum IPadLibraryStorageError: LocalizedError {
  case notAFolder

  public var errorDescription: String? {
    switch self {
    case .notAFolder:
      "Choose a folder, not a file."
    }
  }
}