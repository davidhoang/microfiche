import MicroficheCore
import XCTest

final class InspectorPresentationStateTests: XCTestCase {
  func testRegularWidthColumnFollowsRememberedPreferenceAndSelection() {
    var state = InspectorPresentationState()
    XCTAssertFalse(state.isPresented(isCompact: false, hasSelection: false))
    XCTAssertTrue(state.isPresented(isCompact: false, hasSelection: true))

    for _ in 0..<2 {
      state.toggle(isCompact: false, hasSelection: true)
      XCTAssertFalse(state.isColumnPresented(isCompact: false, hasSelection: true))
      state.toggle(isCompact: false, hasSelection: true)
      XCTAssertTrue(state.isColumnPresented(isCompact: false, hasSelection: true))
    }
  }

  func testTogglingWithoutSelectionChangesNothing() {
    var state = InspectorPresentationState(prefersColumn: false)
    state.toggle(isCompact: false, hasSelection: false)
    state.toggle(isCompact: true, hasSelection: false)
    XCTAssertEqual(state, InspectorPresentationState(prefersColumn: false))
  }

  func testCompactWidthShowsSheetOnlyWhenRequested() {
    var state = InspectorPresentationState()
    XCTAssertFalse(state.isPresented(isCompact: true, hasSelection: true))
    XCTAssertFalse(state.isColumnPresented(isCompact: true, hasSelection: true))

    for _ in 0..<2 {
      state.toggle(isCompact: true, hasSelection: true)
      XCTAssertTrue(state.isSheetPresented(isCompact: true, hasSelection: true))
      state.setPresented(false, isCompact: true, hasSelection: true)
      XCTAssertFalse(state.isSheetPresented(isCompact: true, hasSelection: true))
    }
    XCTAssertTrue(state.prefersColumn, "Compact sheets must not change the column preference")
  }

  func testSizeClassChangesDismissSheetsAndKeepColumnPreferenceInBothDirections() {
    var state = InspectorPresentationState(prefersColumn: false)
    for _ in 0..<2 {
      state.toggle(isCompact: true, hasSelection: true)
      state.sizeClassChanged()
      XCTAssertFalse(state.isPresented(isCompact: false, hasSelection: true))
      XCTAssertFalse(state.isPresented(isCompact: true, hasSelection: true))

      state.toggle(isCompact: false, hasSelection: true)
      state.sizeClassChanged()
      XCTAssertFalse(state.isPresented(isCompact: true, hasSelection: true))
      state.sizeClassChanged()
      XCTAssertTrue(state.isPresented(isCompact: false, hasSelection: true))
      state.toggle(isCompact: false, hasSelection: true)
    }
  }

  func testSystemDismissalWithoutSelectionKeepsColumnPreference() {
    var state = InspectorPresentationState()
    state.setPresented(false, isCompact: false, hasSelection: false)
    XCTAssertTrue(state.prefersColumn)
    state.setPresented(true, isCompact: true, hasSelection: false)
    XCTAssertFalse(state.isSheetRequested)
  }

  func testLosingSelectionClosesSheetWithoutReopeningOnNextSelection() {
    var state = InspectorPresentationState()
    for _ in 0..<2 {
      state.toggle(isCompact: true, hasSelection: true)
      state.selectionChanged(hasSelection: false)
      XCTAssertFalse(state.isSheetPresented(isCompact: true, hasSelection: false))
      state.selectionChanged(hasSelection: true)
      XCTAssertFalse(state.isSheetPresented(isCompact: true, hasSelection: true))
      XCTAssertTrue(state.isColumnPresented(isCompact: false, hasSelection: true))
    }
  }
}
