import MicroficheCore
import SwiftUI

private enum DetailImageLoadState {
  case loading
  case loaded(PlatformImage)
  case failed
}

/// Photo canvas using the Mac Fit / 100% model, with pinch and double tap
/// added for touch.
struct IPadImageDetailView: View {
  let file: ImageFile

  @Environment(\.displayScale) private var displayScale
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

  @State private var loadState: DetailImageLoadState = .loading
  @State private var reloadID = UUID()
  @State private var viewport = PhotoViewport()
  @State private var pinchBaseScale: CGFloat?
  @GestureState private var dragTranslation: CGSize = .zero

  var body: some View {
    extendedCanvas
      .navigationTitle(file.name)
      .navigationBarTitleDisplayMode(.inline)
      .task(id: "\(file.id.uuidString)|\(reloadID.uuidString)") {
        loadState = .loading
        viewport = PhotoViewport()
        pinchBaseScale = nil
        let loaded = await PlatformImageFactory.load(from: file.url)
        guard !Task.isCancelled else { return }
        loadState = loaded.map { .loaded($0) } ?? .failed
      }
  }

  /// Lets the photo extend beneath the sidebar and inspector glass, as on Mac.
  @ViewBuilder
  private var extendedCanvas: some View {
    if reduceTransparency {
      canvas
    } else if #available(iOS 26.0, *) {
      canvas.backgroundExtensionEffect()
    } else {
      canvas
    }
  }

  private var canvas: some View {
    ZStack {
      Color(uiColor: .systemBackground)
        .ignoresSafeArea()

      switch loadState {
      case .loaded(let image):
        inspectableImage(image)
      case .loading:
        ProgressView("Loading image…")
          .accessibilityIdentifier("image-load.loading")
      case .failed:
        ContentUnavailableView {
          Label("Image unavailable", systemImage: "photo.badge.exclamationmark")
        } description: {
          Text("Microfiche couldn't read this image.")
        } actions: {
          Button("Try Again") {
            reloadID = UUID()
          }
          .buttonStyle(.borderedProminent)
          .accessibilityIdentifier("image-load.retry")
        }
      }
    }
    .accessibilityIdentifier("image.detail")
  }

  private func inspectableImage(_ image: PlatformImage) -> some View {
    VStack(spacing: 12) {
      GeometryReader { geometry in
        let pixels = image.size
        let container = geometry.size
        let size = viewport.imageSize(pixels: pixels, viewport: container, displayScale: displayScale)
        let start = viewport.constrainedOffset(viewport.offset, image: size, viewport: container)
        let offset = viewport.constrainedOffset(
          CGSize(
            width: start.width + dragTranslation.width,
            height: start.height + dragTranslation.height
          ),
          image: size,
          viewport: container
        )
        let canPan = viewport.canPan(image: size, viewport: container)

        Color.clear
          .overlay {
            Image(platformImage: image)
              .resizable()
              .interpolation(viewport.mode == .actualSize ? .none : .high)
              .frame(width: size.width, height: size.height)
              .offset(offset)
              .accessibilityIdentifier("image-load.loaded")
          }
          .clipped()
          .contentShape(Rectangle())
          .onTapGesture(count: 2) {
            animateZoom { viewport.toggleZoom(pixels: pixels, viewport: container, displayScale: displayScale) }
          }
          .gesture(magnifyGesture(pixels: pixels, container: container))
          .simultaneousGesture(
            DragGesture()
              .updating($dragTranslation) { value, translation, _ in
                translation = value.translation
              }
              .onEnded { value in
                viewport.pan(by: value.translation, image: size, viewport: container)
              },
            including: canPan ? .all : .none
          )
          .accessibilityElement(children: .ignore)
          .accessibilityLabel("Photo canvas")
          .accessibilityValue(zoomDescription(pixels: pixels, container: container))
          .accessibilityHint("Double-tap to zoom. When zoomed in, drag to pan or use the scroll actions.")
          .accessibilityAction {
            animateZoom { viewport.toggleZoom(pixels: pixels, viewport: container, displayScale: displayScale) }
          }
          .accessibilityZoomAction { action in
            let current = viewport.scale(pixels: pixels, viewport: container, displayScale: displayScale)
            let factor: CGFloat = action.direction == .zoomIn ? 2 : 0.5
            viewport.magnify(
              from: current,
              by: factor,
              pixels: pixels,
              viewport: container,
              displayScale: displayScale
            )
          }
          .accessibilityScrollAction { edge in
            let translation: CGSize
            switch edge {
            case .leading: translation = CGSize(width: 100, height: 0)
            case .trailing: translation = CGSize(width: -100, height: 0)
            case .top: translation = CGSize(width: 0, height: 100)
            case .bottom: translation = CGSize(width: 0, height: -100)
            }
            viewport.pan(by: translation, image: size, viewport: container)
          }
          .accessibilityIdentifier("detail.zoom.canvas")
          .onChange(of: container) { _, newSize in
            viewport.constrain(
              image: viewport.imageSize(pixels: pixels, viewport: newSize, displayScale: displayScale),
              viewport: newSize
            )
          }
          .onChange(of: displayScale) { _, newScale in
            viewport.constrain(
              image: viewport.imageSize(pixels: pixels, viewport: container, displayScale: newScale),
              viewport: container
            )
          }
      }

      HStack(spacing: 8) {
        zoomButton("Fit", mode: .fit, identifier: "detail.zoom.fit")
        zoomButton("100%", mode: .actualSize, identifier: "detail.zoom.actualSize")
      }
      .controlSize(.small)
      .padding(.bottom, 8)
    }
  }

  private func magnifyGesture(pixels: CGSize, container: CGSize) -> some Gesture {
    MagnifyGesture()
      .onChanged { value in
        let base = pinchBaseScale
          ?? viewport.scale(pixels: pixels, viewport: container, displayScale: displayScale)
        pinchBaseScale = base
        viewport.magnify(
          from: base,
          by: value.magnification,
          pixels: pixels,
          viewport: container,
          displayScale: displayScale
        )
      }
      .onEnded { _ in
        pinchBaseScale = nil
      }
  }

  private func zoomButton(_ title: String, mode: PhotoViewport.Mode, identifier: String) -> some View {
    Button(title) {
      animateZoom { viewport.select(mode) }
    }
    .buttonStyle(.bordered)
    .tint(viewport.mode == mode ? Color.accentColor : Color.secondary)
    .accessibilityValue(viewport.mode == mode ? "Selected" : "Not selected")
    .accessibilityIdentifier(identifier)
    .help(mode == .fit ? "Fit image in the view" : "Actual size: one image pixel per display pixel")
  }

  private func animateZoom(_ change: () -> Void) {
    withAnimation(MicroficheMotion.transition(reducedMotion: reduceMotion), change)
  }

  private func zoomDescription(pixels: CGSize, container: CGSize) -> String {
    switch viewport.mode {
    case .fit:
      return "Fit"
    case .actualSize:
      return "100%"
    case .custom:
      let scale = viewport.scale(pixels: pixels, viewport: container, displayScale: displayScale)
      let percent = Int((scale * displayScale * 100).rounded())
      return "\(percent)%"
    }
  }
}
