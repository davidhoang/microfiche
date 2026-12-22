import MicroficheCore
import SwiftUI

/// Image grid shared by iPad and iPhone.
///
/// Regular-width iPad follows the Mac selection model: a tap selects and the
/// inspector follows, and a double tap opens the image. Layouts where a tap
/// should show the image (compact width, or a detail column beside the grid)
/// pass `tapOpensDetail`.
struct IPadGridView: View {
  let images: [ImageFile]
  @Binding var selectedImageID: UUID?
  var thumbnailSize: CGFloat
  var tapOpensDetail: Bool
  var onOpenDetail: (UUID) -> Void

  @Environment(\.displayScale) private var displayScale

  private var columns: [GridItem] {
    let tile = thumbnailSize + ThumbnailMetrics.selectionInset * 2
    return [GridItem(.adaptive(minimum: tile, maximum: tile + 40), spacing: GridThumbnailSizing.spacing)]
  }

  var body: some View {
    ScrollView {
      LazyVGrid(columns: columns, spacing: GridThumbnailSizing.spacing) {
        ForEach(images) { file in
          let isSelected = selectedImageID == file.id
          IPadThumbnailCell(
            file: file,
            size: thumbnailSize,
            decodePixelSize: GridThumbnailSizing.maximum * displayScale
          )
          .contentSelectionChrome(isSelected: isSelected, isFocused: isSelected)
          .contentShape(RoundedRectangle(cornerRadius: ThumbnailMetrics.selectionCornerRadius, style: .continuous))
          .onTapGesture {
            activate(file)
          }
          .simultaneousGesture(
            TapGesture(count: 2).onEnded { open(file) },
            including: tapOpensDetail ? .none : .all
          )
          .contextMenu {
            Button("Open", systemImage: "arrow.up.left.and.arrow.down.right") {
              open(file)
            }
            ShareLink(item: file.url) {
              Label("Share", systemImage: "square.and.arrow.up")
            }
          }
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(file.name)
          .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
          .accessibilityAction { activate(file) }
          .accessibilityAction(named: "Open") { open(file) }
          .accessibilityIdentifier("image.cell.\(file.name)")
        }
      }
      .padding()
    }
    .background(Color(uiColor: .systemBackground))
    .accessibilityIdentifier("library.grid")
  }

  private func activate(_ file: ImageFile) {
    selectedImageID = file.id
    if tapOpensDetail {
      onOpenDetail(file.id)
    }
  }

  private func open(_ file: ImageFile) {
    selectedImageID = file.id
    onOpenDetail(file.id)
  }
}

private enum ThumbnailLoadState {
  case loading
  case loaded(PlatformImage)
  case failed
}

/// Square tile with the whole image fitted inside, matching the Mac grid.
private struct IPadThumbnailCell: View {
  let file: ImageFile
  let size: CGFloat
  let decodePixelSize: CGFloat

  @State private var loadState: ThumbnailLoadState = .loading

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: ThumbnailMetrics.cornerRadius, style: .continuous)

    ZStack {
      Color(uiColor: .systemBackground)

      switch loadState {
      case .loaded(let thumbnail):
        Image(platformImage: thumbnail)
          .resizable()
          .interpolation(.medium)
          .aspectRatio(contentMode: .fit)
      case .loading:
        shape.fill(Color(uiColor: .quaternaryLabel).opacity(0.18))
      case .failed:
        Image(systemName: "photo")
          .font(.system(size: size * 0.3))
          .symbolRenderingMode(.hierarchical)
          .foregroundStyle(.secondary)
      }
    }
    .frame(width: size, height: size)
    .clipShape(shape)
    .overlay {
      shape.strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
    }
    // Decoding at the largest slider size keeps resizing from re-decoding
    // every visible thumbnail on each slider step.
    .task(id: "\(file.id.uuidString)|\(Int(decodePixelSize))") {
      loadState = .loading
      let pixelSize = decodePixelSize
      let url = file.url
      let thumbnail = await Task.detached(priority: .utility) {
        PlatformImageFactory.thumbnail(from: url, maxPixelSize: pixelSize)
      }.value
      guard !Task.isCancelled else { return }
      loadState = thumbnail.map { .loaded($0) } ?? .failed
    }
  }
}
