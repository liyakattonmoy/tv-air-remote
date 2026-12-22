import SwiftUI

@main struct RemoteApp: App {
    @StateObject private var model = RemoteModel()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup { RemoteView(model: model).preferredColorScheme(.dark).statusBarHidden(false) }
            .onChange(of: phase) { _, p in if p == .active { model.wake() } else if p == .background { model.sleep() } }
    }
}
