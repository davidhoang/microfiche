import MicroficheCore
import SwiftUI

struct IPadInspectorView: View {
  let file: ImageFile?

  @State private var metadata: PhotoTechnicalMetadata?

  var body: some View {
    Group {
      if let file {
        inspectorContent(for: file)
      } else {
        ContentUnavailableView(
          "No selection",
          systemImage: "photo",
          description: Text("Select an image to view file and camera details.")
        )
      }
    }
    .padding()
    .background(Color(uiColor: .secondarySystemGroupedBackground))
  }

  @ViewBuilder
  private func inspectorContent(for file: ImageFile) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        VStack(alignment: .leading, spacing: 4) {
          Text(file.name)
            .font(.headline)
          Text(file.url.deletingLastPathComponent().path)
            .font(.caption)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
        }

        if let metadata, !metadata.rows.isEmpty {
          VStack(alignment: .leading, spacing: 8) {
            Text("Camera")
              .font(.subheadline.weight(.semibold))
            ForEach(metadata.rows, id: \.0) { label, value in
              HStack(alignment: .firstTextBaseline) {
                Text(label)
                  .foregroundStyle(.secondary)
                  .frame(width: 88, alignment: .leading)
                Text(value)
                  .textSelection(.enabled)
                Spacer(minLength: 0)
              }
              .font(.subheadline)
            }
          }
        } else {
          Text("No EXIF metadata")
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }

        Text("Finder labels and tags are available on macOS in this release.")
          .font(.caption)
          .foregroundStyle(.tertiary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .task(id: file.id) {
      metadata = nil
      metadata = PhotoMetadataReader.read(from: file.url)
    }
  }
}