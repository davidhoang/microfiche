import MicroficheCore
import SwiftUI

/// Persists the inspector column preference like the Mac app's `AppStorage`
/// flags, and keeps compact sheet requests per view.
@propertyWrapper
struct PersistedInspectorState: DynamicProperty {
  @AppStorage private var prefersColumn: Bool
  @State private var isSheetRequested = false

  init(_ key: String, prefersColumnByDefault: Bool) {
    _prefersColumn = AppStorage(wrappedValue: prefersColumnByDefault, key)
  }

  var wrappedValue: InspectorPresentationState {
    get {
      InspectorPresentationState(
        prefersColumn: prefersColumn,
        isSheetRequested: isSheetRequested
      )
    }
    nonmutating set {
      if prefersColumn != newValue.prefersColumn {
        prefersColumn = newValue.prefersColumn
      }
      if isSheetRequested != newValue.isSheetRequested {
        isSheetRequested = newValue.isSheetRequested
      }
    }
  }

  var projectedValue: Binding<InspectorPresentationState> {
    Binding(
      get: { wrappedValue },
      set: { wrappedValue = $0 }
    )
  }
}

/// Shared Info control for library and detail toolbars. The name matches the
/// Mac toolbar; the symbol reflects whether Info opens a column or a sheet.
struct InspectorToggleButton: View {
  let isPresented: Bool
  let isEnabled: Bool
  let isCompact: Bool
  let identifier: String
  let action: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Button {
      withAnimation(MicroficheMotion.panel(reducedMotion: reduceMotion)) {
        action()
      }
    } label: {
      Label(title, systemImage: isCompact ? "info.circle" : "sidebar.right")
    }
    .disabled(!isEnabled)
    .help(title)
    .accessibilityHint(
      isEnabled
        ? "Shows metadata for the selected image"
        : "Select an image to inspect its metadata"
    )
    .accessibilityIdentifier(identifier)
  }

  private var title: String {
    isPresented ? "Hide Info" : "Show Info"
  }
}

private struct MobileInspectorPresentation<InspectorContent: View>: ViewModifier {
  let isCompact: Bool
  let hasSelection: Bool
  @Binding var state: InspectorPresentationState
  let inspectorContent: () -> InspectorContent

  func body(content: Content) -> some View {
    content
      // The column binding stays false in compact width so the system never
      // converts the column into an unrequested sheet.
      .inspector(isPresented: columnBinding) {
        inspectorContent()
          .inspectorColumnWidth(
            min: InspectorLayout.minimumWidth,
            ideal: InspectorLayout.idealWidth,
            max: InspectorLayout.maximumWidth
          )
      }
      .sheet(isPresented: sheetBinding) {
        NavigationStack {
          inspectorContent()
            .navigationTitle("Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
              ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                  state.setPresented(false, isCompact: true, hasSelection: hasSelection)
                }
                .accessibilityIdentifier("inspector.done")
              }
            }
        }
        .presentationDetents([.medium, .large])
      }
  }

  private var columnBinding: Binding<Bool> {
    Binding(
      get: { state.isColumnPresented(isCompact: isCompact, hasSelection: hasSelection) },
      set: { presented in
        // Ignore the column closing because the layout narrowed; only a
        // regular-width change reflects the person's preference.
        guard !isCompact else { return }
        state.setPresented(presented, isCompact: false, hasSelection: hasSelection)
      }
    )
  }

  private var sheetBinding: Binding<Bool> {
    Binding(
      get: { state.isSheetPresented(isCompact: isCompact, hasSelection: hasSelection) },
      set: { presented in
        state.setPresented(presented && isCompact, isCompact: true, hasSelection: hasSelection)
      }
    )
  }
}

extension View {
  /// Mac-style inspector: a trailing column in regular width and a resizable
  /// sheet in compact width.
  func microficheInspector<InspectorContent: View>(
    isCompact: Bool,
    hasSelection: Bool,
    state: Binding<InspectorPresentationState>,
    @ViewBuilder content: @escaping () -> InspectorContent
  ) -> some View {
    modifier(MobileInspectorPresentation(
      isCompact: isCompact,
      hasSelection: hasSelection,
      state: state,
      inspectorContent: content
    ))
  }
}
