import MicroficheCore
import SwiftUI

private enum DetailImageLoadState {
  case loading
  case loaded(PlatformImage)
  case failed
}

struct IPadImageDetailView: View {
  let file: ImageFile

  @State private var loadState: DetailImageLoadState = .loading
  @State private var zoomScale: CGFloat = 1
  @State private var lastZoomScale: CGFloat = 1
  @State private var contentOffset: CGSize = .zero
  @State private var lastDragOffset: CGSize = .zero

  var body: some View {
    GeometryReader { geometry in
      ZStack {
        Color(uiColor: .systemBackground)
          .ignoresSafeArea()

        switch loadState {
        case .loaded(let image):
          zoomableImage(image, in: geometry.size)
        case .loading:
          ProgressView()
        case .failed:
          ContentUnavailableView("Unable to load image", systemImage: "photo")
        }
      }
    }
    .navigationTitle(file.name)
    .navigationBarTitleDisplayMode(.inline)
    .task(id: file.id) {
      loadState = .loading
      zoomScale = 1
      lastZoomScale = 1
      contentOffset = .zero
      lastDragOffset = .zero
      let loaded = await PlatformImageFactory.load(from: file.url)
      loadState = loaded.map { .loaded($0) } ?? .failed
    }
  }

  @ViewBuilder
  private func zoomableImage(_ platformImage: PlatformImage, in containerSize: CGSize) -> some View {
    let fitted = fittedSize(for: platformImage, in: containerSize)
    Image(platformImage: platformImage)
      .resizable()
      .interpolation(.high)
      .frame(width: fitted.width, height: fitted.height)
      .scaleEffect(zoomScale)
      .offset(contentOffset)
      .gesture(magnificationGesture)
      .simultaneousGesture(dragGesture)
      .animation(.easeOut(duration: 0.12), value: zoomScale)
      .accessibilityLabel("Photo \(file.name)")
      .accessibilityHint("Pinch to zoom and drag to pan when zoomed in.")
  }

  private var magnificationGesture: some Gesture {
    MagnificationGesture()
      .onChanged { value in
        let proposed = lastZoomScale * value
        zoomScale = min(max(proposed, 1), 4)
        if zoomScale == 1 {
          contentOffset = .zero
          lastDragOffset = .zero
        }
      }
      .onEnded { _ in
        lastZoomScale = zoomScale
      }
  }

  private var dragGesture: some Gesture {
    DragGesture()
      .onChanged { value in
        guard zoomScale > 1.01 else { return }
        contentOffset = CGSize(
          width: lastDragOffset.width + value.translation.width,
          height: lastDragOffset.height + value.translation.height
        )
      }
      .onEnded { _ in
        lastDragOffset = contentOffset
      }
  }

  private func fittedSize(for platformImage: PlatformImage, in container: CGSize) -> CGSize {
    let pixelSize = platformImage.size
    guard pixelSize.width > 0, pixelSize.height > 0 else {
      return CGSize(width: container.width, height: container.height)
    }
    let widthScale = container.width / pixelSize.width
    let heightScale = container.height / pixelSize.height
    let scale = min(widthScale, heightScale, 1)
    return CGSize(width: pixelSize.width * scale, height: pixelSize.height * scale)
  }
}