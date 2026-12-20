import Darwin
import Foundation

public struct LibraryIndexEntry: Codable, Equatable, Sendable {
  public let path: String
  public let modificationDate: Date?
  public let fileSize: Int?
  public var metadataChangeDate: Date? = nil

  public var imageFile: ImageFile {
    ImageFile(url: URL(fileURLWithPath: path))
  }

  public init(
    path: String,
    modificationDate: Date?,
    fileSize: Int?,
    metadataChangeDate: Date? = nil
  ) {
    self.path = path
    self.modificationDate = modificationDate
    self.fileSize = fileSize
    self.metadataChangeDate = metadataChangeDate
  }
}

public enum LibraryIndexScanner {
  public static func scan(
    root: URL,
    fileManager: FileManager = .default
  ) -> [LibraryIndexEntry] {
    var entries: [LibraryIndexEntry] = []
    let keys: [URLResourceKey] = [
      .isRegularFileKey,
      .contentModificationDateKey,
      .fileSizeKey,
    ]
    guard let enumerator = fileManager.enumerator(
      at: root,
      includingPropertiesForKeys: keys,
      options: [.skipsHiddenFiles, .skipsPackageDescendants]
    ) else {
      return entries
    }

    for case let fileURL as URL in enumerator {
      if let entry = entry(for: fileURL, fileManager: fileManager) {
        entries.append(entry)
      }
    }
    return entries
  }

  private static func entry(
    for url: URL,
    fileManager: FileManager
  ) -> LibraryIndexEntry? {
    guard SupportedImageExtensions.contains(url) else { return nil }
    let keys: Set<URLResourceKey> = [
      .isRegularFileKey,
      .contentModificationDateKey,
      .fileSizeKey,
    ]
    guard let values = try? url.resourceValues(forKeys: keys),
      values.isRegularFile == true
    else {
      return nil
    }

    var attributes = stat()
    let metadataChangeDate: Date? = url.withUnsafeFileSystemRepresentation { path in
      guard let path, stat(path, &attributes) == 0 else { return nil }
      return Date(
        timeIntervalSince1970: Double(attributes.st_ctimespec.tv_sec)
          + Double(attributes.st_ctimespec.tv_nsec) / 1_000_000_000
      )
    }
    return LibraryIndexEntry(
      path: normalizedPath(url),
      modificationDate: values.contentModificationDate,
      fileSize: values.fileSize,
      metadataChangeDate: metadataChangeDate
    )
  }

  private static func normalizedPath(_ url: URL) -> String {
    url.standardizedFileURL.resolvingSymlinksInPath().path
  }
}