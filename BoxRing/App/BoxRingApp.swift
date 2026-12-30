import SwiftUI

@main
struct BoxRingApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            MainStageView(container: container)
                .preferredColorScheme(.light)
                .onChange(of: scenePhase) { _, newPhase in
                    container.handleScenePhaseChange(newPhase)
                }
        }
    }
}
