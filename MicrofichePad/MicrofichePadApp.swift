import SwiftUI

@main
struct MicrofichePadApp: App {
  @StateObject private var library = MobileLibraryModel(storage: .shared)

  var body: some Scene {
    WindowGroup {
      IPadContentView()
        .environmentObject(library)
    }
  }
}