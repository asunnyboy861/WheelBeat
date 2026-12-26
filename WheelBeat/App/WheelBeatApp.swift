import SwiftUI

@main
struct WheelBeatApp: App {
    @StateObject private var app = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .environmentObject(app.player)
                .tint(Color.wbAmber)
                .preferredColorScheme(nil)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background || phase == .inactive {
                        app.player.saveState()
                    }
                }
        }
    }
}
