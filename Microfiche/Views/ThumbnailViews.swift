//
//  ThumbnailViews.swift
//  Microfiche
//
//  Created by David Hoang on 6/8/25.
//

import SwiftUI

// MARK: - Optimized Image Loading

struct OptimizedAsyncImage: View {
    let file: ImageFile
    let size: CGFloat
    var decodeSize: CGFloat? = nil
    var isResizing: Bool = false

    @State private var image: NSImage?
    @State private var isLoading = false
    @State private var hasError = false
    @State private var activeDecodeSize: CGFloat?
    @State private var refreshGeneration: UInt = 0
    @State private var readiness: LibraryImageReadiness = .readable

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(isResizing ? .low : .medium)
                    .aspectRatio(contentMode: .fit)
            } else {
                statusContent
            }
        }
        .accessibilityIdentifier(displayedReadiness.accessibilityIdentifier)
        .onAppear(perform: syncActiveDecodeSize)
        .onChange(of: size) { _, _ in
            syncActiveDecodeSize()
        }
        .onChange(of: decodeSize) { _, _ in
            syncActiveDecodeSize()
        }
        .onChange(of: isResizing) { _, _ in
            syncActiveDecodeSize()
        }
        .task(id: cacheIdentity) {
            await loadThumbnail()
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .microficheCloudItemDidBecomeReadable)
        ) { notification in
            guard MicroficheCloudItemNotification.path(from: notification)
                == file.url.path else { return }
            refreshGeneration &+= 1
        }
    }

    private var resolvedDecodeSize: CGFloat {
        activeDecodeSize ?? decodeSize ?? size
    }

    private var cacheIdentity: String {
        "\(file.id)|\(Int(resolvedDecodeSize.rounded()))|\(refreshGeneration)"
    }

    private var displayedReadiness: LibraryImageReadiness {
        if image != nil {
            return .readable
        }
        return readiness
    }

    @ViewBuilder
    private var statusContent: some View {
        switch displayedReadiness {
        case .placeholder:
            thumbnailSymbol("icloud.and.arrow.down")
        case .downloading:
            ProgressView()
                .controlSize(.small)
        case .failed, .missing:
            thumbnailSymbol("photo")
        case .readable:
            if hasError {
                thumbnailSymbol("photo")
            } else {
                thumbnailPlaceholder
            }
        }
    }

    private var thumbnailPlaceholder: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Color(NSColor.quaternaryLabelColor).opacity(isLoading ? 0.18 : 0.12))
    }

    private func thumbnailSymbol(_ name: String) -> some View {
        Image(systemName: name)
            .foregroundColor(.secondary)
            .font(.system(size: size * 0.3))
            .symbolRenderingMode(.hierarchical)
    }

    private func syncActiveDecodeSize() {
        let target = decodeSize ?? size

        if isResizing {
            if activeDecodeSize == nil {
                activeDecodeSize = target
            }
            return
        }

        if activeDecodeSize != target {
            activeDecodeSize = target
        }
    }

    private func loadThumbnail() async {
        let cache = ImageCache.shared
        let size = resolvedDecodeSize
        if let cached = cache.getImage(for: file, size: size) {
            image = cached
            isLoading = false
            hasError = false
            return
        }

        isLoading = true
        hasError = false
        let loaded = await cache.thumbnail(for: file, size: size) { status in
            guard !Task.isCancelled else { return }
            readiness = status
            if !status.shouldDecodeImage { image = nil }
        }
        guard !Task.isCancelled else { return }
        image = loaded
        isLoading = false
        hasError = loaded == nil && readiness == .readable
    }
}

// MARK: - File Thumbnail

struct FileThumbnailView: View {
    let file: ImageFile
    let size: CGFloat
    let decodeSize: CGFloat?
    let aspectRatio: CGFloat
    let isResizing: Bool
    let onRename: (URL, String) -> Void

    init(
        file: ImageFile,
        size: CGFloat,
        decodeSize: CGFloat? = nil,
        aspectRatio: CGFloat = 1,
        isResizing: Bool = false,
        onRename: @escaping (URL, String) -> Void
    ) {
        self.file = file
        self.size = size
        self.decodeSize = decodeSize
        self.aspectRatio = aspectRatio
        self.isResizing = isResizing
        self.onRename = onRename
    }

    var body: some View {
        let height = size / aspectRatio

        ZStack {
            Color(NSColor.controlBackgroundColor)

            OptimizedAsyncImage(
                file: file,
                size: size,
                decodeSize: decodeSize,
                isResizing: isResizing
            )
            .frame(width: size, height: height)
        }
        .frame(width: size, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        }
    }
}
