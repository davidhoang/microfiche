import XCTest
@testable import Microfiche

final class ThumbnailLoadingTests: XCTestCase {
    private let png = Data(base64Encoded:
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
    )!

    @MainActor
    func testRevisitingGridAndListUsesOnlyResidentThumbnails() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let lock = NSLock()
        var probes = 0
        let cache = ImageCache(directory: root.appendingPathComponent("cache")) { url in
            XCTAssertFalse(Thread.isMainThread, "File status must be resolved off the UI thread")
            lock.withLock { probes += 1 }
            return LibraryImageReadiness.resolving(url: url)
        }
        let files = try (0..<24).map { index in
            let url = root.appendingPathComponent("photo-\(index).png")
            try png.write(to: url)
            return ImageFile(url: url)
        }
        for size in [CGFloat(40), GridThumbnailSizing.decodeSize] {
            for file in files {
                let image = await cache.thumbnail(for: file, size: size)
                XCTAssertNotNil(image)
            }
            let coldCount = lock.withLock { probes }
            for _ in 0..<2 {
                for file in files.reversed() {
                    let image = await cache.thumbnail(for: file, size: size) { _ in
                        XCTFail("Resident thumbnails should bypass file-status updates")
                    }
                    XCTAssertNotNil(image)
                }
                XCTAssertEqual(lock.withLock { probes }, coldCount)
            }
        }
        XCTAssertEqual(lock.withLock { probes }, files.count * 2)
    }

    @MainActor
    func testUnavailableThumbnailCanBeRetriedAndClearedTwice() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = ImageFile(url: root.appendingPathComponent("photo.png"))
        let lock = NSLock()
        var status = LibraryImageReadiness.placeholder
        let cache = ImageCache(directory: root.appendingPathComponent("cache")) { _ in
            XCTAssertFalse(Thread.isMainThread)
            return lock.withLock { status }
        }
        try png.write(to: file.url)
        for _ in 0..<2 {
            for unavailable in [LibraryImageReadiness.placeholder, .missing, .failed("offline")] {
                lock.withLock { status = unavailable }
                var reported: [LibraryImageReadiness] = []
                let image = await cache.thumbnail(for: file, size: 40) { reported.append($0) }
                XCTAssertNil(image)
                XCTAssertEqual(reported, [unavailable])
            }
            lock.withLock { status = .downloading }
            var reported: [LibraryImageReadiness] = []
            let image = await cache.thumbnail(for: file, size: 40) { reported.append($0) }
            XCTAssertNotNil(image)
            XCTAssertEqual(reported, [.downloading])
            cache.clearCacheForFile(at: file.url)
        }
    }
}
