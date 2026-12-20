import SwiftUI

@main
struct MicrofichePadApp: App {
  @StateObject private var library = IPadLibraryModel()

  var body: some Scene {
    WindowGroup {
      IPadContentView()
        .environmentObject(library)
    }
  }
}