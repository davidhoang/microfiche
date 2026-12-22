import MicroficheCore
import SwiftUI

/// Focused image with the same toolbar and inspector behavior as the Mac
/// detail view: Info and Share grouped on the trailing side, and an inspector
/// that stays available while viewing.
struct MobilePhotoDetailScreen: View {
  let file: ImageFile

  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @PersistedInspectorState("detailMetadataPresented", prefersColumnByDefault: true)
  private var inspector

  private var isCompact: Bool { horizontalSizeClass == .compact }

  var body: some View {
    IPadImageDetailView(file: file)
      .microficheInspector(isCompact: isCompact, hasSelection: true, state: $inspector) {
        IPadInspectorView(file: file)
      }
      .toolbar {
        ToolbarItemGroup(placement: .primaryAction) {
          InspectorToggleButton(
            isPresented: inspector.isPresented(isCompact: isCompact, hasSelection: true),
            isEnabled: true,
            isCompact: isCompact,
            identifier: "detail.inspector.toggle"
          ) {
            inspector.toggle(isCompact: isCompact, hasSelection: true)
          }

          ShareLink(item: file.url) {
            Label("Share", systemImage: "square.and.arrow.up")
          }
          .accessibilityLabel("Share \(file.name)")
          .accessibilityIdentifier("detail.share")
        }
      }
      .onChange(of: horizontalSizeClass) { _, _ in
        inspector.sizeClassChanged()
      }
  }
}

/// Mac copy for a detail route whose image left the library.
struct MobileImageUnavailableView: View {
  var body: some View {
    ContentUnavailableView(
      "Image Unavailable",
      systemImage: "photo.badge.exclamationmark",
      description: Text("The image is no longer part of this library.")
    )
  }
}
