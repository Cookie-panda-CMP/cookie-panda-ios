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
///   `edge`       → the real `.cookiePanda(...)` container with the standard
///                  banner against `-edge <url> -token <token>`. With
///                  `-script vendors -snapshot <dir>` it walks the vendor list
///                  and Criteo's details page through the accessibility tree
///                  (no touches needed) and asks for a screenshot at each step
///                  by writing `<dir>/want-<name>`; the caller saves
///                  `<dir>/<name>.png` (e.g. `simctl io … screenshot`).
@main
struct CookiePandaExampleApp: App {
    init() {
        // The scripted walk reads the accessibility tree, which SwiftUI only
        // builds while an accessibility client is on. Simulator harness only.
        #if targetEnvironment(simulator)
        if UserDefaults.standard.string(forKey: "script") != nil,
           let h = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
           let f = dlsym(h, "_AXSSetAutomationEnabled") {
            unsafeBitCast(f, to: (@convention(c) (Int32) -> Void).self)(1)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            if CommandLine.arguments.contains("custom") {
                CustomBannerDemo()
            } else if CommandLine.arguments.contains("edge") {
                EdgeDemo()
            } else {
                RootView()
            }
        }
    }
}

// MARK: - Standard container against an edge (+ scripted vendor walk)

struct EdgeDemo: View {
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
                     onChange: { last = "analytics \($0.analytics), advertising \($0.advertising)" })
        .task {
            guard UserDefaults.standard.string(forKey: "script") == "vendors",
                  let dir = UserDefaults.standard.string(forKey: "snapshot") else { return }
            await VendorWalk(dir: dir, vendor: UserDefaults.standard.string(forKey: "vendor") ?? "Criteo SA").run()
        }
    }
}

/// Drives layer 1 → vendor list → a vendor's details page → switch → Back →
/// Save through `accessibilityActivate()`, the same entry VoiceOver uses.
@MainActor struct VendorWalk {
    let dir: String
    let vendor: String

    func run() async {
        log("start")
        guard await waitTap("See our") else {
            return log("no vendor link on layer 1; seen: \(elements().compactMap(\.accessibilityLabel).prefix(40))")
        }
        if await wait(vendor, seconds: 6) == nil {
            log("vendor list not open after the layer-1 link; tapping Vendors")
            _ = await waitTap("Vendors")
        }
        guard await wait(vendor) != nil else {
            return log("no \(vendor) row; seen: \(elements().compactMap(\.accessibilityLabel).prefix(60))")
        }
        await pause(1.5)
        await shot("1-list")
        guard await waitTap(vendor) else { return log("row did not open") }
        guard await wait("IAB TCF vendor") != nil else { return log("details page did not open") }
        await pause(2)
        await shot("2-detail-top")
        // Wait for the storage list to finish loading (edge → direct → failed).
        for _ in 0..<40 where find("Loading what it stores") != nil { await pause(0.5) }
        scroll(to: "WHAT IT STORES ON YOUR DEVICE")
        await pause(1)
        await shot("3-detail-storage")
        scroll(to: "STORAGE ON THIS DEVICE")
        await pause(1)
        await shot("3b-detail-middle")
        scrollToTop()
        await pause(0.5)
        log("details switch before: \(findSwitch("Allow \(vendor)")?.accessibilityValue ?? "?")")
        log("activate switch: \(findSwitch("Allow \(vendor)")?.accessibilityActivate() ?? false)")
        await pause(1)
        log("details switch after: \(findSwitch("Allow \(vendor)")?.accessibilityValue ?? "?")")
        await shot("2c-detail-switched-on")
        pop()
        await pause(1.5)
        log("list switch after Back: \(findSwitch("Allow \(vendor)")?.accessibilityValue ?? "?")")
        await shot("5-list-after-back")
        pop()
        await pause(1.5)
        await shot("6-customize-root")
        guard await waitTap("Save choices") else { return log("no Save choices") }
        await pause(3)
        log("done")
    }

    // MARK: accessibility tree

    private var windows: [UIWindow] {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).filter { !$0.isHidden }
    }

    private func elements() -> [NSObject] {
        var out = [NSObject]()
        var seen = Set<ObjectIdentifier>()
        func walk(_ e: NSObject, _ depth: Int) {
            guard depth < 80, seen.insert(ObjectIdentifier(e)).inserted else { return }
            if let v = e as? UIView, v.isHidden || v.alpha < 0.01 || (v.window == nil && !(v is UIWindow)) { return }
            if e.isAccessibilityElement { out.append(e) }
            if let kids = e.accessibilityElements as? [NSObject] {
                kids.forEach { walk($0, depth + 1) }
            } else {
                let n = e.accessibilityElementCount()
                if n != NSNotFound && n > 0 {
                    for i in 0..<n { if let c = e.accessibilityElement(at: i) as? NSObject { walk(c, depth + 1) } }
                }
            }
            if let v = e as? UIView { v.subviews.forEach { walk($0, depth + 1) } }
        }
        windows.forEach { walk($0, 0) }
        return out
    }

    /// Visible element whose label starts with `prefix` (on screen first).
    private func find(_ prefix: String) -> NSObject? {
        let screen = UIScreen.main.bounds
        let hits = elements().filter { ($0.accessibilityLabel ?? "").hasPrefix(prefix) }
        return hits.first { screen.intersects($0.accessibilityFrame) } ?? hits.first
    }

    /// A Toggle: same label, but it carries a value ("0" / "1").
    private func findSwitch(_ label: String) -> NSObject? {
        let screen = UIScreen.main.bounds
        return elements().first {
            $0.accessibilityLabel == label && !($0.accessibilityValue ?? "").isEmpty
                && screen.intersects($0.accessibilityFrame)
        }
    }

    private func wait(_ prefix: String, seconds: Double = 30) async -> NSObject? {
        for _ in 0..<Int(seconds * 4) {
            if let e = find(prefix) { return e }
            await pause(0.25)
        }
        return nil
    }

    private func waitTap(_ prefix: String) async -> Bool {
        guard let e = await wait(prefix) else { return false }
        let ok = e.accessibilityActivate()
        log("activate \(prefix): \(ok)")
        return ok
    }

    private func scrollViews() -> [UIScrollView] {
        var out = [UIScrollView]()
        func walk(_ v: UIView) {
            if let s = v as? UIScrollView, !(s is UICollectionView), !(s is UITableView), !(s is UITextView),
               s.window != nil, s.contentSize.height > s.bounds.height + 1 { out.append(s) }
            v.subviews.forEach(walk)
        }
        windows.forEach(walk)
        return out
    }

    /// Scrolls the details page so the card titled `title` sits near the top.
    private func scroll(to title: String) {
        guard let sv = scrollViews().last, let e = find(title) else { return log("can't scroll to \(title)") }
        let svTop = sv.convert(sv.bounds, to: nil).minY
        let delta = e.accessibilityFrame.minY - svTop - sv.adjustedContentInset.top - 14
        let maxY = max(0, sv.contentSize.height - sv.bounds.height + sv.adjustedContentInset.bottom)
        let y = min(maxY, max(-sv.adjustedContentInset.top, sv.contentOffset.y + delta))
        sv.setContentOffset(CGPoint(x: 0, y: y), animated: false)
    }

    private func scrollToTop() {
        guard let sv = scrollViews().last else { return }
        sv.setContentOffset(CGPoint(x: 0, y: -sv.adjustedContentInset.top), animated: false)
    }

    /// Back, as the navigation bar's back button does.
    private func pop() {
        func nav(_ vc: UIViewController?) -> UINavigationController? {
            guard let vc else { return nil }
            if let p = vc.presentedViewController, let n = nav(p) { return n }
            if let n = vc as? UINavigationController, n.viewControllers.count > 1 { return n }
            for c in vc.children { if let n = nav(c) { return n } }
            return nil
        }
        let n = windows.lazy.compactMap { nav($0.rootViewController) }.first
        n?.popViewController(animated: true)
        log("pop: \(n != nil)")
    }

    // MARK: screenshots + log

    private func shot(_ name: String) async {
        let want = dir + "/want-" + name
        let png = dir + "/" + name + ".png"
        FileManager.default.createFile(atPath: want, contents: Data())
        for _ in 0..<80 where !FileManager.default.fileExists(atPath: png) { await pause(0.25) }
        log("shot \(name): \(FileManager.default.fileExists(atPath: png))")
    }

    private func pause(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }

    private func log(_ s: String) {
        let line = "\(Date()) \(s)\n"
        let path = dir + "/walk.log"
        if let h = FileHandle(forWritingAtPath: path) { h.seekToEndOfFile(); h.write(Data(line.utf8)); h.closeFile() }
        else { FileManager.default.createFile(atPath: path, contents: Data(line.utf8)) }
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
