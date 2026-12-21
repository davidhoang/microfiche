import MicroficheCore
import SwiftUI

/// Inspector content shared by iPad and iPhone. Section order, titles, and
/// status copy match the Mac inspector; editing Finder metadata stays on Mac.
struct IPadInspectorView: View {
  let file: ImageFile?

  var body: some View {
    Group {
      if let file {
        InspectorContent(file: file)
          .id(file.id)
      } else {
        ContentUnavailableView(
          "No Selection",
          systemImage: "photo",
          description: Text("Select an image to inspect its metadata.")
        )
      }
    }
    .accessibilityIdentifier("inspector.content")
  }
}

private enum TechnicalMetadataState {
  case loading
  case available(PhotoTechnicalMetadata)
  case unavailable
}

private struct FileInfo: Sendable {
  var type: String
  var size: String?
  var created: String?
  var modified: String?
}

private struct InspectorContent: View {
  let file: ImageFile

  @State private var technical: TechnicalMetadataState = .loading
  @State private var fileInfo: FileInfo?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        header
        fileInfoSection
        technicalSection

        Text("Finder labels, tags, and comments are editable in Microfiche on Mac.")
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
      .padding(20)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .task(id: file.id) {
      technical = .loading
      let url = file.url
      let loaded = await Task.detached(priority: .userInitiated) {
        (InspectorContent.readFileInfo(url: url), PhotoMetadataReader.read(from: url))
      }.value
      guard !Task.isCancelled else { return }
      fileInfo = loaded.0
      if let metadata = loaded.1, !metadata.rows.isEmpty {
        technical = .available(metadata)
      } else {
        technical = .unavailable
      }
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(file.name)
        .font(.headline)
        .lineLimit(2)
        .textSelection(.enabled)
        .accessibilityIdentifier("inspector.current-file")
      Text(file.url.deletingLastPathComponent().path)
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(2)
        .textSelection(.enabled)
    }
  }

  private var fileInfoSection: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("File Info")
        .font(.headline)
      VStack(alignment: .leading, spacing: 6) {
        InspectorInfoRow(label: "Type", value: file.url.pathExtension.uppercased())
        if let size = fileInfo?.size {
          InspectorInfoRow(label: "Size", value: size)
        }
        if let created = fileInfo?.created {
          InspectorInfoRow(label: "Created", value: created)
        }
        if let modified = fileInfo?.modified {
          InspectorInfoRow(label: "Modified", value: modified)
        }
      }
    }
  }

  private var technicalSection: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Technical")
        .font(.headline)

      switch technical {
      case .loading:
        HStack(spacing: 8) {
          ProgressView()
            .controlSize(.small)
          Text("Reading image metadata…")
            .foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .accessibilityIdentifier("inspector.technical.loading")
      case .available(let metadata):
        VStack(alignment: .leading, spacing: 6) {
          ForEach(metadata.rows, id: \.0) { label, value in
            InspectorInfoRow(label: label, value: value)
          }
        }
      case .unavailable:
        Text("No embedded photo metadata")
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .accessibilityIdentifier("inspector.technical.unavailable")
      }
    }
  }

  private nonisolated static func readFileInfo(url: URL) -> FileInfo {
    let values = try? url.resourceValues(forKeys: [.fileSizeKey, .creationDateKey, .contentModificationDateKey])
    let dateStyle = Date.FormatStyle(date: .abbreviated, time: .shortened)
    return FileInfo(
      type: url.pathExtension.uppercased(),
      size: values?.fileSize.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) },
      created: values?.creationDate?.formatted(dateStyle),
      modified: values?.contentModificationDate?.formatted(dateStyle)
    )
  }
}

/// Label and value pair laid out like the Mac inspector's `InfoRow`.
private struct InspectorInfoRow: View {
  let label: String
  let value: String

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(label)
        .foregroundStyle(.secondary)
        .frame(minWidth: 72, alignment: .leading)
      Text(value)
        .textSelection(.enabled)
      Spacer(minLength: 0)
    }
    .font(.subheadline)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
    .accessibilityValue(value)
  }
}
