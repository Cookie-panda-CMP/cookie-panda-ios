import SwiftUI
import CookiePanda

/// Minimal host app to preview the iOS consent banner on the simulator.
@main
struct CookiePandaExampleApp: App {
    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(.sRGB, red: 0.95, green: 0.96, blue: 0.97, opacity: 1).ignoresSafeArea()
                CookiePandaBannerView(
                    config: BannerConfig(),
                    onAcceptAll: {},
                    onRejectAll: {}
                )
            }
        }
    }
}
