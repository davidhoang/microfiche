import MicroficheCore
import SwiftUI

struct IPadGridView: View {
  let images: [ImageFile]
  @Binding var selectedImageID: UUID?
  var thumbnailSize: CGFloat
  var onOpenDetail: (UUID) -> Void

  private var columns: [GridItem] {
    [GridItem(.adaptive(minimum: thumbnailSize, maximum: thumbnailSize + 40), spacing: 12)]
  }

  var body: some View {
    ScrollView {
      LazyVGrid(columns: columns, spacing: 12) {
        ForEach(images) { file in
          IPadThumbnailCell(
            file: file,
            size: thumbnailSize,
            isSelected: selectedImageID == file.id
          )
          .onTapGesture {
            selectedImageID = file.id
          }
          .onTapGesture(count: 2) {
            selectedImageID = file.id
            onOpenDetail(file.id)
          }
          .accessibilityAddTraits(selectedImageID == file.id ? .isSelected : [])
        }
      }
      .padding()
    }
    .background(Color(uiColor: .systemGroupedBackground))
  }
}

private enum ThumbnailLoadState {
  case loading
  case loaded(PlatformImage)
  case failed
}

private struct IPadThumbnailCell: View {
  let file: ImageFile
  let size: CGFloat
  let isSelected: Bool

  @State private var loadState: ThumbnailLoadState = .loading

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .fill(Color(uiColor: .secondarySystemBackground))
        .frame(width: size, height: size)

      switch loadState {
      case .loaded(let thumbnail):
        Image(platformImage: thumbnail)
          .resizable()
          .scaledToFill()
          .frame(width: size, height: size)
          .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
      case .loading:
        ProgressView()
      case .failed:
        Image(systemName: "photo")
          .foregroundStyle(.secondary)
      }
    }
    .overlay {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 3)
    }
    .task(id: "\(file.id.uuidString)|\(Int(size))") {
      loadState = .loading
      let thumbnail = await Task.detached(priority: .utility) {
        PlatformImageFactory.thumbnail(from: file.url, maxPixelSize: size * 2)
      }.value
      guard !Task.isCancelled else { return }
      loadState = thumbnail.map { .loaded($0) } ?? .failed
    }
    .accessibilityLabel(file.name)
  }
}