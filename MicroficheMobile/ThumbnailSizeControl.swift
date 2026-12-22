import SwiftUI

/// Continuous thumbnail size control matching the Mac toolbar slider.
struct ThumbnailSizeSlider: View {
  @Binding var size: CGFloat

  var body: some View {
    HStack(spacing: 6) {
      Image(systemName: "photo")
        .font(.caption2)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)

      Slider(value: $size, in: GridThumbnailSizing.minimum...GridThumbnailSizing.maximum)
        .frame(minWidth: 110, idealWidth: 140, maxWidth: 180)
        .accessibilityLabel("Thumbnail size")
        .accessibilityValue("\(Int(size.rounded())) points")

      Image(systemName: "photo.fill")
        .font(.body)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }
    .help("Thumbnail Size")
    .accessibilityIdentifier("toolbar.thumbnail-size")
  }
}

/// Principal toolbar slot in regular width, as on Mac. Compact width moves the
/// control to the bottom toolbar so the navigation title stays visible.
struct ThumbnailSizeToolbarItem: ToolbarContent {
  @Binding var size: CGFloat
  let isCompact: Bool

  var body: some ToolbarContent {
    if isCompact {
      ToolbarItem(placement: .bottomBar) {
        ThumbnailSizeSlider(size: $size)
      }
    } else {
      ToolbarItem(placement: .principal) {
        ThumbnailSizeSlider(size: $size)
      }
      .hideSharedBackgroundIfAvailable()
    }
  }
}
