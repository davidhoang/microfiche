//
//  ImageCache.swift
//  Microfiche
//
//  Created by David Hoang on 6/8/25.
//

import AppKit
import Foundation
import ImageIO
import PDFKit

final class ImageCache {
    static let shared = ImageCache()

    typealias Completion = (NSImage?) -> Void

    private let cache = NSCache<NSString, NSImage>()
    private let fileManager = FileManager.default
    private let cacheDirectory: URL
    private let stateQueue = DispatchQueue(label: "com.microfiche.thumbnailcache.state")
    private let resolveReadiness: (URL) -> LibraryImageReadiness

    // The grid already has a stable file ID. A RAM hit needs no path resolution.
    private struct Key: Hashable {
        let fileID: UUID
        let size: Int
        var objectKey: NSString { "\(fileID.uuidString)_\(size)" as NSString }
    }

    private var inFlight: [Key: Task<NSImage?, Never>] = [:]
    private var memoryKeysByFile: [UUID: Set<Key>] = [:]

    init(
        directory: URL? = nil,
        resolveReadiness: @escaping (URL) -> LibraryImageReadiness = { LibraryImageReadiness.resolving(url: $0) }
    ) {
        cacheDirectory = directory ?? fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first!
            .appendingPathComponent("MicroficheThumbnails")
        self.resolveReadiness = resolveReadiness
        try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        cache.countLimit = 300
        cache.totalCostLimit = 80 * 1024 * 1024
    }

    func clearCache() {
        stateQueue.sync {
            inFlight.values.forEach { $0.cancel() }
            inFlight.removeAll()
            memoryKeysByFile.removeAll()
            cache.removeAllObjects()
            try? fileManager.removeItem(at: cacheDirectory)
            try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        }
    }

    func getImage(for url: URL, size: CGFloat) -> NSImage? {
        getImage(for: ImageFile(url: url), size: size)
    }

    func getImage(for file: ImageFile, size: CGFloat) -> NSImage? {
        let key = Key(fileID: file.id, size: Int(size.rounded()))
        return cache.object(forKey: key.objectKey)
    }

    func thumbnail(
        for file: ImageFile,
        size: CGFloat,
        onReadiness: (@MainActor (LibraryImageReadiness) -> Void)? = nil
    ) async -> NSImage? {
        let key = Key(fileID: file.id, size: Int(size.rounded()))
        if let cached = cache.object(forKey: key.objectKey) { return cached }

        guard !Task.isCancelled else { return nil }
        let status = resolveReadiness(file.url)
        await onReadiness?(status)
        guard status.shouldDecodeImage, !Task.isCancelled else { return nil }
        if status == .downloading {
            do {
                try await ICloudItemDownloadCoordinator.shared.prepareForReading(file.url)
            } catch {
                if !Task.isCancelled { await onReadiness?(.failed(error.localizedDescription)) }
                return nil
            }
        }

        guard !Task.isCancelled else { return nil }
        let work = stateQueue.sync { () -> Task<NSImage?, Never> in
            if let running = inFlight[key] { return running }
            let task = Task.detached(priority: Task.currentPriority) { [self] () -> NSImage? in
                defer {
                    stateQueue.sync {
                        if !Task.isCancelled { inFlight.removeValue(forKey: key) }
                    }
                }
                return loadImageFromDiskOrSource(for: file, size: size, key: key)
            }
            inFlight[key] = task
            return task
        }
        let image = await work.value
        // The source may have disappeared or gone offline during the decode.
        if image == nil, !Task.isCancelled { await onReadiness?(resolveReadiness(file.url)) }
        return image
    }

    func loadImage(for url: URL, size: CGFloat, completion: @escaping Completion) {
        Task {
            let image = await thumbnail(for: ImageFile(url: url), size: size)
            await MainActor.run { completion(image) }
        }
    }

    func prefetchImage(for url: URL, size: CGFloat) {
        Task(priority: .utility) {
            _ = await thumbnail(for: ImageFile(url: url), size: size)
        }
    }

    func clearCacheForFile(at url: URL) {
        let fileID = ImageIdentity.stableID(for: url)
        let pathKey = ImageIdentity.cacheKey(for: url)
        stateQueue.sync {
            for key in inFlight.keys.filter({ $0.fileID == fileID }) {
                inFlight.removeValue(forKey: key)?.cancel()
            }
            for key in memoryKeysByFile.removeValue(forKey: fileID) ?? [] {
                cache.removeObject(forKey: key.objectKey)
            }
            if let contents = try? fileManager.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) {
                for file in contents where file.deletingPathExtension().lastPathComponent.hasPrefix(pathKey) {
                    try? fileManager.removeItem(at: file)
                }
            }
        }
    }

    private func loadImageFromDiskOrSource(for file: ImageFile, size: CGFloat, key: Key) -> NSImage? {
        if let cached = cache.object(forKey: key.objectKey) { return cached }
        guard !Task.isCancelled else { return nil }
        let diskKey = cacheKey(for: file.url, size: size)
        let diskImage = loadImageFromDisk(for: file.url, key: diskKey)
        guard let image = diskImage ?? autoreleasepool(invoking: {
            createThumbnail(for: file.url, size: size)
        }) else { return nil }

        stateQueue.sync {
            guard !Task.isCancelled else { return }
            cache.setObject(image, forKey: key.objectKey, cost: cacheCost(for: image))
            memoryKeysByFile[key.fileID, default: []].insert(key)
        }
        if diskImage == nil {
            persistImage(image, diskKey: diskKey, key: key)
        }
        return Task.isCancelled ? nil : image
    }

    private func loadImageFromDisk(for sourceURL: URL, key: String) -> NSImage? {
        let cacheURL = cacheURL(forKey: key)

        guard fileManager.fileExists(atPath: cacheURL.path) else {
            return nil
        }

        if let cacheAttributes = try? fileManager.attributesOfItem(atPath: cacheURL.path),
           let sourceAttributes = try? fileManager.attributesOfItem(atPath: sourceURL.path),
           let cacheModDate = cacheAttributes[.modificationDate] as? Date,
           let sourceModDate = sourceAttributes[.modificationDate] as? Date,
           sourceModDate > cacheModDate {
            try? fileManager.removeItem(at: cacheURL)
            return nil
        }

        return NSImage(contentsOf: cacheURL)
    }

    private func createThumbnail(for url: URL, size: CGFloat) -> NSImage? {
        switch url.pathExtension.lowercased() {
        case "pdf":
            return createPDFThumbnail(for: url, size: size)
        case "svg":
            return NSImage(contentsOf: url)
        default:
            return createRasterThumbnail(for: url, size: size)
        }
    }

    private func createRasterThumbnail(for url: URL, size: CGFloat) -> NSImage? {
        guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return NSImage(contentsOf: url)
        }

        let maxPixelSize = max(1, Int(ceil(size * 2)))
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]

        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
            return NSImage(contentsOf: url)
        }

        return NSImage(
            cgImage: cgImage,
            size: NSSize(width: CGFloat(cgImage.width), height: CGFloat(cgImage.height))
        )
    }

    private func createPDFThumbnail(for url: URL, size: CGFloat) -> NSImage? {
        guard let pdfDocument = PDFDocument(url: url),
              let page = pdfDocument.page(at: 0) else {
            return nil
        }

        return page.thumbnail(of: .init(width: size * 2, height: size * 2), for: .cropBox)
    }

    private func persistImage(_ image: NSImage, diskKey: String, key: Key) {
        Task.detached(priority: .utility) { [self] in
            guard let data = image.pngData else { return }
            stateQueue.sync {
                // A clear or replacement can finish while PNG encoding is in progress.
                guard cache.object(forKey: key.objectKey) === image else { return }
                try? data.write(to: cacheURL(forKey: diskKey), options: .atomic)
            }
        }
    }

    private func cacheURL(forKey key: String) -> URL {
        cacheDirectory
            .appendingPathComponent(key)
            .appendingPathExtension("png")
    }

    private func cacheKey(for url: URL, size: CGFloat) -> String {
        let pathKey = ImageIdentity.cacheKey(for: url)
        let sizeString = String(format: "%.0f", size)
        return "\(pathKey)_\(sizeString)"
    }

    private func cacheCost(for image: NSImage) -> Int {
        Int(image.size.width * image.size.height * 4)
    }
}
