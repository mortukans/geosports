import SwiftUI

@main
struct GeoSportsApp: App {
    @State private var app = AppState.make()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .preferredColorScheme(.light)
                .tint(GS.Palette.turf)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { app.clockTick += 1; app.online?.flush() }
                    if phase == .active || phase == .background { app.syncReminders() }
                }
        }
    }
}
