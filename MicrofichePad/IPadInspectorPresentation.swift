import MicroficheCore
import SwiftUI

struct IPadInspectorPresentation: ViewModifier {
  @Binding var isInspectorColumnPresented: Bool
  let selectedImage: ImageFile?

  func body(content: Content) -> some View {
    content
      .inspector(isPresented: $isInspectorColumnPresented) {
        IPadInspectorView(file: selectedImage)
          .inspectorColumnWidth(min: 260, ideal: 300, max: 360)
      }
  }
}