import SwiftUI
import CookiePanda

/// Minimal harness for eyeballing the SDK's consent UI on the simulator.
/// Launch with the `customize` argument to open layer-2 directly; otherwise the
/// first-surface banner overlays the host screen.
@main
struct CookiePandaExampleApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
    }
}

/// A handful of fake vendors so the layer-2 vendor list has something to show.
private let sampleVendors: [GvlVendor] = (1...40).map {
    GvlVendor(id: $0, name: "Vendor \($0)", purposes: [1, 2, 3], policyUrl: "https://example.com/privacy")
}

struct RootView: View {
    enum Stage { case banner, customize, dismissed }
    @State private var stage: Stage = .banner

    var body: some View {
        ZStack {
            // Stand-in for the host app behind the banner.
            VStack(spacing: 10) {
                Spacer()
                Text("Your app content").font(.title3).foregroundStyle(.secondary)
                Text("The Cookie Panda banner overlays on first launch.")
                    .font(.footnote).foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center).padding(.horizontal, 40)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground).ignoresSafeArea())

            switch stage {
            case .banner:
                CookiePandaBannerView(
                    config: BannerConfig(showSettings: true),
                    onAcceptAll: { stage = .dismissed },
                    onRejectAll: { stage = .dismissed },
                    onCustomize: { stage = .customize }
                )
            case .customize:
                CustomizeView(
                    config: BannerConfig(),
                    vendors: sampleVendors,
                    onSave: { _, _, _ in stage = .dismissed },
                    onAcceptAll: { stage = .dismissed },
                    onClose: { stage = .dismissed }
                )
            case .dismissed:
                EmptyView()
            }
        }
        .onAppear {
            if CommandLine.arguments.contains("customize") { stage = .customize }
        }
    }
}
