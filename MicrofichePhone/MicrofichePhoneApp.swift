import SwiftUI

@main
struct MicrofichePhoneApp: App {
  @StateObject private var library = MobileLibraryModel(storage: .phoneShared)

  var body: some Scene {
    WindowGroup {
      DuoContentView()
        .environmentObject(library)
    }
  }
}