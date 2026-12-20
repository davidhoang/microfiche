import MicroficheCore
import SwiftUI

struct IPadInspectorPresentation: ViewModifier {
  let horizontalSizeClass: UserInterfaceSizeClass?
  @Binding var isInspectorColumnPresented: Bool
  let selectedImage: ImageFile?

  func body(content: Content) -> some View {
    if horizontalSizeClass == .regular {
      content
        .inspector(isPresented: $isInspectorColumnPresented) {
          IPadInspectorView(file: selectedImage)
            .inspectorColumnWidth(min: 260, ideal: 300, max: 360)
        }
    } else {
      content
    }
  }
}