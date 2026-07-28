import SwiftUI
import CookiePanda

/// Minimal harness for eyeballing the SDK's consent UI on the simulator — and
/// for capturing the IAB submission screenshots.
///
/// Launch arguments:
///   `customize`  → open layer 2 directly
///   `vendors`    → open layer 2 with the vendor list already pushed (what the
///                  layer-1 "See our N vendors" link does — policy check #6)
///   `resurface`  → start in the post-decision state so the floating
///                  "Privacy choices" control is on screen (checks #31/#32)
@main
struct CookiePandaExampleApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
    }
}

/// The 12 IAB vendors disclosed by our validation property, with their REAL
/// GVL v169 values (legal bases, cookie max-age, retention, data categories)
/// so the layer-2 disclosure line renders exactly what a user would see.
private let sampleVendors: [GvlVendor] = [
    GvlVendor(id: 755, name: "Google Advertising Products", purposes: [1, 3, 4], policyUrl: "https://example.com/privacy", legIntPurposes: [2, 7, 9, 10], usesCookies: true, cookieMaxAgeSeconds: 34190000, stdRetention: 548, dataDeclaration: [1, 2, 3, 4, 5, 6, 7, 8, 9]),
    GvlVendor(id: 52, name: "Magnite, Inc. ", purposes: [1, 3, 4], policyUrl: "https://example.com/privacy", legIntPurposes: [2, 7, 10], usesCookies: true, cookieMaxAgeSeconds: 31536000, stdRetention: 28, dataDeclaration: [1, 2, 3, 4, 5, 6, 7, 8]),
    GvlVendor(id: 76, name: "PubMatic, Inc", purposes: [1, 3, 4], policyUrl: "https://example.com/privacy", legIntPurposes: [2, 7, 9, 10], usesCookies: true, cookieMaxAgeSeconds: 157852800, stdRetention: 40, dataDeclaration: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]),
    GvlVendor(id: 10, name: "Index Exchange Inc. ", purposes: [1, 2, 4, 7, 10], policyUrl: "https://example.com/privacy", legIntPurposes: [], usesCookies: true, cookieMaxAgeSeconds: 31536000, stdRetention: 0, dataDeclaration: [1, 2, 3, 4, 5, 6, 7]),
    GvlVendor(id: 69, name: "OpenX", purposes: [1, 3, 4, 7, 10, 11], policyUrl: "https://example.com/privacy", legIntPurposes: [2], usesCookies: true, cookieMaxAgeSeconds: 31536000, stdRetention: 90, dataDeclaration: [1, 2, 3, 4, 5, 6]),
    GvlVendor(id: 28, name: "Triple Lift, Inc.", purposes: [1, 3, 4], policyUrl: "https://example.com/privacy", legIntPurposes: [2, 7, 9, 10], usesCookies: true, cookieMaxAgeSeconds: 7776000, stdRetention: 45, dataDeclaration: [1, 2, 3, 4, 5, 6, 7, 8, 9]),
    GvlVendor(id: 13, name: "Sovrn, Inc.", purposes: [1, 2, 3, 5, 7, 9, 10], policyUrl: "https://example.com/privacy", legIntPurposes: [], usesCookies: true, cookieMaxAgeSeconds: 31536000, stdRetention: 180, dataDeclaration: [1, 2, 3, 4, 5, 6, 7]),
    GvlVendor(id: 21, name: "The UK Trade Desk Ltd", purposes: [1, 3, 4], policyUrl: "https://example.com/privacy", legIntPurposes: [2, 7, 10], usesCookies: true, cookieMaxAgeSeconds: 31536000, stdRetention: 99, dataDeclaration: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]),
    GvlVendor(id: 25, name: "Yahoo EMEA Limited", purposes: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], policyUrl: "https://example.com/privacy", legIntPurposes: [], usesCookies: true, cookieMaxAgeSeconds: 64800000, stdRetention: 400, dataDeclaration: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]),
    GvlVendor(id: 91, name: "Criteo SA", purposes: [1, 2, 3, 4, 7, 9, 10], policyUrl: "https://example.com/privacy", legIntPurposes: [], usesCookies: true, cookieMaxAgeSeconds: 33696000, stdRetention: 390, dataDeclaration: [1, 2, 3, 4, 5, 6, 7, 8, 9]),
    GvlVendor(id: 164, name: "Outbrain UK Limited", purposes: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], policyUrl: "https://example.com/privacy", legIntPurposes: [], usesCookies: true, cookieMaxAgeSeconds: 34186659, stdRetention: 396, dataDeclaration: [1, 2, 3, 4, 5, 6, 7, 8]),
    GvlVendor(id: 42, name: "Taboola Europe Limited", purposes: [1, 2, 3, 4, 5, 6, 7, 8, 10, 11], policyUrl: "https://example.com/privacy", legIntPurposes: [9], usesCookies: true, cookieMaxAgeSeconds: 31556926, stdRetention: 396, dataDeclaration: [1, 2, 3, 4, 5, 6, 7, 8]),
]

struct RootView: View {
    enum Stage { case banner, customize, vendors, decided }
    @State private var stage: Stage = .banner

    private var config: BannerConfig { BannerConfig(showSettings: true) }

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
                // Layer 1 — full TCF v2.2 disclosure with the live vendor count
                // interpolated, plus the direct vendor-list link (#6).
                CookiePandaBannerView(
                    config: config,
                    vendorCount: sampleVendors.count,
                    onAcceptAll: { stage = .decided },
                    onRejectAll: { stage = .decided },
                    onCustomize: { stage = .customize },
                    onShowVendors: { stage = .vendors }
                )
            case .customize, .vendors:
                CustomizeView(
                    config: config,
                    vendors: sampleVendors,
                    withLI: true, // consent-li: show the LI object controls in the harness
                    openVendorList: stage == .vendors,
                    onSave: { _, _, _, _, _ in stage = .decided },
                    onAcceptAll: { stage = .decided },
                    onClose: { stage = .decided }
                )
            case .decided:
                // Post-decision: the floating resurface control the SDK mounts
                // once a decision exists (#31/#32). Tapping it reopens layer 1.
                ResurfaceControl(config: config) { stage = .banner }
            }
        }
        .onAppear {
            let args = CommandLine.arguments
            if args.contains("customize") { stage = .customize }
            if args.contains("vendors") { stage = .vendors }
            if args.contains("resurface") { stage = .decided }
        }
    }
}
