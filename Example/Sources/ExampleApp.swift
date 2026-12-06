import SwiftUI
import UIKit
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
///   `custom`     → the real `.cookiePanda(...)` container with the app's own
///                  layer 1 (Enterprise "Your own banner"). It needs an edge
///                  whose config says `custom_ui_allowed: true`: pass
///                  `-edge http://127.0.0.1:8787 -token cp_demo`. Optional
///                  `-autoAction customize|vendors|accept|close` presses that
///                  action after two seconds, and `-snapshot <dir>` saves the
///                  window before and after it (for screenshots).
@main
struct CookiePandaExampleApp: App {
    var body: some Scene {
        WindowGroup {
            if CommandLine.arguments.contains("custom") {
                CustomBannerDemo()
            } else {
                RootView()
            }
        }
    }
}

// MARK: - Your own banner (Enterprise)

struct CustomBannerDemo: View {
    private let edge = URL(string: UserDefaults.standard.string(forKey: "edge") ?? "https://edge.cookiepanda.app")!
    private let token = UserDefaults.standard.string(forKey: "token") ?? "cp_demo"
    @State private var last = "No decision yet"

    var body: some View {
        VStack(spacing: 10) {
            Spacer()
            Text("Your app content").font(.title3).foregroundStyle(.secondary)
            Text(last).font(.footnote).foregroundStyle(.tertiary)
            Button("Privacy choices") { CookiePandaPreferences.open() }.padding(.top, 8)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .cookiePanda(token: token, apiBaseUrl: edge, rememberDecision: false,
                     onChange: { last = "analytics \($0.analytics), advertising \($0.advertising)" }) { content, actions in
            SampleConsentBanner(content: content, actions: actions)
        }
        .task {
            // `-autoAction none -snapshot <dir>`: whatever layer 1 shows (the
            // standard banner when the config does not allow a custom one).
            guard UserDefaults.standard.string(forKey: "autoAction") == "none",
                  let shots = UserDefaults.standard.string(forKey: "snapshot") else { return }
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            snapshotWindow(to: shots + "/0-screen.png")
        }
    }
}

/// A publisher-drawn layer 1. It follows the rules in the README: the whole
/// message, the purposes and the vendor link under the TCF, Accept all and
/// Reject all the same size side by side, Customize on the same screen.
struct SampleConsentBanner: View {
    let content: CustomBannerContent
    let actions: CustomBannerActions
    private let brand = Color(red: 0.36, green: 0.13, blue: 0.71)

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.4).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "lock.shield.fill").font(.title2).foregroundStyle(brand)
                    Text(content.title).font(.title3.bold())
                    Spacer()
                    Button(action: actions.close) {
                        Image(systemName: "xmark").font(.footnote.bold()).padding(8)
                            .background(Circle().fill(Color(.tertiarySystemFill)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(content.reopened ? "Close" : content.rejectText)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(content.message).font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !content.purposes.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(content.purposesLabel).font(.caption.bold()).foregroundStyle(brand)
                                ForEach(content.purposes, id: \.self) { name in
                                    Label(name, systemImage: "checkmark.circle").font(.footnote)
                                }
                                if !content.specialFeatures.isEmpty {
                                    Text("\(content.specialFeaturesLabel): \(content.specialFeatures.joined(separator: ", "))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 12).fill(brand.opacity(0.07)))
                        }
                    }
                }
                .frame(maxHeight: 320)
                if let vendors = content.vendorsText {
                    Button(vendors, action: actions.showVendors).font(.subheadline.weight(.semibold)).tint(brand)
                }
                HStack(spacing: 10) {
                    if content.showReject {
                        Button(action: actions.rejectAll) {
                            Text(content.rejectText).bold().frame(maxWidth: .infinity).padding(.vertical, 14)
                        }
                        .foregroundStyle(brand)
                        .background(Capsule().fill(brand.opacity(0.12)))
                    }
                    Button(action: actions.acceptAll) {
                        Text(content.acceptText).bold().frame(maxWidth: .infinity).padding(.vertical, 14)
                    }
                    .foregroundStyle(.white)
                    .background(Capsule().fill(brand))
                }
                .buttonStyle(.plain)
                if content.canCustomize {
                    Button(content.customizeText, action: actions.customize)
                        .font(.subheadline.weight(.medium)).tint(brand)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 28).fill(Color(.systemBackground)).ignoresSafeArea(edges: .bottom))
        }
        .task {
            guard let action = UserDefaults.standard.string(forKey: "autoAction") else { return }
            let shots = UserDefaults.standard.string(forKey: "snapshot")
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if let shots { snapshotWindow(to: shots + "/1-custom-banner.png") }
            switch action {
            case "customize": actions.customize()
            case "vendors": actions.showVendors()
            case "accept": actions.acceptAll()
            case "close": actions.close()
            default: break
            }
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if let shots { snapshotWindow(to: shots + "/2-after-\(action).png") }
        }
    }
}

/// Saves the app's windows and any presented sheet as one PNG. On Mac Catalyst
/// a sheet lives in its own window, so it is drawn centered over a dim.
@MainActor private func snapshotWindow(to path: String) {
    let windows = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        .filter { !$0.isHidden }.sorted { $0.windowLevel < $1.windowLevel }
    guard let base = windows.first else { return }
    let image = UIGraphicsImageRenderer(bounds: base.bounds).image { r in
        for w in windows { w.drawHierarchy(in: w.frame, afterScreenUpdates: true) }
        var presented = base.rootViewController?.presentedViewController
        while let vc = presented, let view = vc.view {
            let ctx = r.cgContext
            let inSameWindow = view.window === base
            let origin = inSameWindow ? view.convert(CGPoint.zero, to: nil)
                : CGPoint(x: (base.bounds.width - view.bounds.width) / 2, y: (base.bounds.height - view.bounds.height) / 2)
            if !inSameWindow {
                UIColor.black.withAlphaComponent(0.4).setFill()
                ctx.fill(base.bounds)
                UIColor.systemBackground.setFill()
                UIBezierPath(roundedRect: CGRect(origin: origin, size: view.bounds.size), cornerRadius: 14).fill()
            }
            ctx.saveGState()
            ctx.translateBy(x: origin.x, y: origin.y)
            view.layer.render(in: ctx)
            ctx.restoreGState()
            presented = vc.presentedViewController
        }
    }
    try? image.pngData()?.write(to: URL(fileURLWithPath: path))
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
