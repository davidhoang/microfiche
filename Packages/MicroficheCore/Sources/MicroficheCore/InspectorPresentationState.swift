import Foundation

/// Inspector rules shared with the Mac library and detail views.
///
/// In regular width the inspector is a trailing column whose open or closed
/// state is remembered. In compact width it is a sheet that appears only when
/// requested. Without a selection there is nothing to inspect, so neither shows.
public struct InspectorPresentationState: Equatable, Sendable {
  public var prefersColumn: Bool
  public var isSheetRequested: Bool

  public init(prefersColumn: Bool = true, isSheetRequested: Bool = false) {
    self.prefersColumn = prefersColumn
    self.isSheetRequested = isSheetRequested
  }

  public func isColumnPresented(isCompact: Bool, hasSelection: Bool) -> Bool {
    !isCompact && hasSelection && prefersColumn
  }

  public func isSheetPresented(isCompact: Bool, hasSelection: Bool) -> Bool {
    isCompact && hasSelection && isSheetRequested
  }

  public func isPresented(isCompact: Bool, hasSelection: Bool) -> Bool {
    isCompact
      ? isSheetPresented(isCompact: isCompact, hasSelection: hasSelection)
      : isColumnPresented(isCompact: isCompact, hasSelection: hasSelection)
  }

  public mutating func toggle(isCompact: Bool, hasSelection: Bool) {
    guard hasSelection else { return }
    if isCompact {
      isSheetRequested.toggle()
    } else {
      prefersColumn.toggle()
    }
  }

  /// Applies a change reported by the system, such as swiping a sheet away.
  public mutating func setPresented(_ presented: Bool, isCompact: Bool, hasSelection: Bool) {
    if isCompact {
      isSheetRequested = presented && hasSelection
    } else {
      guard hasSelection else { return }
      prefersColumn = presented
    }
  }

  /// A sheet never reappears by itself after the layout changes width.
  public mutating func sizeClassChanged() {
    isSheetRequested = false
  }

  /// Losing the selection closes a requested sheet so it does not pop back
  /// up when the next image is selected.
  public mutating func selectionChanged(hasSelection: Bool) {
    if !hasSelection {
      isSheetRequested = false
    }
  }
}
