import SwiftUI

// Shared visual language for iPad and iPhone. Values mirror
// `Microfiche/Views/LiquidGlassDesign.swift` and `GridThumbnailSizing` in
// `Microfiche/ContentView.swift`; change them together so selection, motion,
// and sizing stay consistent with the Mac app.

// MARK: - Motion

enum MicroficheMotion {
  /// Instant feedback for selection and chrome changes.
  static let snap = Animation.easeOut(duration: 0.1)
  /// Slightly longer for view transitions that need a beat of continuity.
  static let transition = Animation.easeOut(duration: 0.14)
  /// Fluid movement for structural panels that resize the content canvas.
  static let panel = Animation.spring(response: 0.32, dampingFraction: 0.9)

  static func snap(reducedMotion: Bool) -> Animation? {
    reducedMotion ? nil : snap
  }

  static func transition(reducedMotion: Bool) -> Animation? {
    reducedMotion ? nil : transition
  }

  static func panel(reducedMotion: Bool) -> Animation? {
    reducedMotion ? nil : panel
  }
}

enum MicroficheContrast {
  static func selectionFillOpacity(increased: Bool) -> Double {
    increased ? 0.22 : 0.1
  }

  static func selectionStrokeOpacity(increased: Bool) -> Double {
    increased ? 1 : 0.9
  }

  static func selectionStrokeWidth(increased: Bool) -> CGFloat {
    increased ? 3 : 2
  }
}

// MARK: - Layout

enum GridThumbnailSizing {
  static let minimum: CGFloat = 80
  static let maximum: CGFloat = 180
  /// Matches the Mac default.
  static let regularDefault: CGFloat = 120
  /// Smaller starting size so iPhone shows three columns in portrait.
  static let compactDefault: CGFloat = 96
  static let spacing: CGFloat = 12
}

enum ThumbnailMetrics {
  static let cornerRadius: CGFloat = 6
  static let selectionCornerRadius: CGFloat = 8
  /// Padding the selection chrome adds around every tile, selected or not.
  static let selectionInset: CGFloat = 3
}

enum InspectorLayout {
  static let minimumWidth: CGFloat = 280
  static let idealWidth: CGFloat = 320
  static let maximumWidth: CGFloat = 420
}

// MARK: - Selection

extension View {
  /// Crisp content selection without glow or lift, matching the Mac grid.
  func contentSelectionChrome(
    isSelected: Bool,
    isFocused: Bool = false,
    cornerRadius: CGFloat = ThumbnailMetrics.selectionCornerRadius
  ) -> some View {
    modifier(ContentSelectionChromeModifier(
      isSelected: isSelected,
      isFocused: isFocused,
      cornerRadius: cornerRadius
    ))
  }
}

private struct ContentSelectionChromeModifier: ViewModifier {
  let isSelected: Bool
  let isFocused: Bool
  let cornerRadius: CGFloat
  @Environment(\.colorSchemeContrast) private var contrast

  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    let increased = contrast == .increased

    content
      .padding(ThumbnailMetrics.selectionInset)
      .background(
        isSelected
          ? Color.accentColor.opacity(
            MicroficheContrast.selectionFillOpacity(increased: increased)
          )
          : Color.clear,
        in: shape
      )
      .overlay {
        if isSelected || isFocused {
          shape.strokeBorder(
            Color.accentColor.opacity(
              MicroficheContrast.selectionStrokeOpacity(increased: increased)
            ),
            lineWidth: isFocused
              ? MicroficheContrast.selectionStrokeWidth(increased: increased)
              : (increased ? 2 : 1.5)
          )
        }
      }
  }
}

// MARK: - Toolbar

extension ToolbarContent {
  /// Custom slider clusters sit directly on the bar, as on Mac; ordinary
  /// buttons keep the system Liquid Glass background.
  @ToolbarContentBuilder
  func hideSharedBackgroundIfAvailable() -> some ToolbarContent {
    if #available(iOS 26, *) {
      sharedBackgroundVisibility(.hidden)
    } else {
      self
    }
  }
}
