import Foundation
import SwiftUI

/// The text rules of the vendor list + vendor details page. Every Cookie Panda
/// SDK formats these the same way (durations, the row summary, the header
/// subline, the storage table), so keep this in step with the other SDKs.
enum VendorFormat {
    /// Between the parts of a row summary.
    static let summarySeparator = "  ·  "

    /// Whole days from seconds, at least 1.
    static func days(fromSeconds s: Int) -> Int {
        max(1, Int((Double(s) / 86400).rounded()))
    }

    /// `d >= 60` → months (`round(d / 30.4)`), else days ("1 day" singular).
    static func durationParts(days d: Int) -> (value: String, unit: String) {
        if d >= 60 {
            let m = Int((Double(d) / 30.4).rounded())
            return ("\(m)", m == 1 ? "month" : "months")
        }
        return ("\(d)", d == 1 ? "day" : "days")
    }

    static func duration(days d: Int) -> String {
        let p = durationParts(days: d)
        return "\(p.value) \(p.unit)"
    }

    static func count(_ n: Int, _ one: String, _ many: String) -> String {
        "\(n) \(n == 1 ? one : many)"
    }

    /// A storage item's lifetime: 0 / null / negative is a session item.
    static func expires(seconds: Int?) -> String {
        guard let s = seconds, s > 0 else { return "Session" }
        return duration(days: days(fromSeconds: s))
    }

    /// The vendor's cookie lifetime in days, or nil when it has none to state.
    static func cookieDays(_ v: GvlVendor) -> Int? {
        guard v.usesCookies, let s = v.cookieMaxAgeSeconds, s > 0 else { return nil }
        return days(fromSeconds: s)
    }

    /// The vendor list row's second line, e.g.
    /// "3 purposes  ·  4 on legitimate interest  ·  cookies up to 13 months  ·  keeps data 18 months".
    static func summary(_ v: GvlVendor) -> String {
        var parts = [String]()
        parts.append(v.purposes.isEmpty ? "No consent purposes" : count(v.purposes.count, "purpose", "purposes"))
        if !v.legIntPurposes.isEmpty { parts.append("\(v.legIntPurposes.count) on legitimate interest") }
        if !v.usesCookies {
            parts.append("no cookies")
        } else if let d = cookieDays(v) {
            parts.append("cookies up to \(duration(days: d))")
        } else {
            parts.append("session cookies")
        }
        if let r = v.stdRetention, r > 0 { parts.append("keeps data \(duration(days: r))") }
        return parts.joined(separator: summarySeparator)
    }

    /// The details page header line, e.g.
    /// "IAB TCF vendor 91 · 7 purposes · 2 special purposes · 3 features".
    /// Zero parts are left out, except purposes.
    static func subline(_ v: GvlVendor) -> String {
        var parts = ["IAB TCF vendor \(v.id)", count(v.purposes.count, "purpose", "purposes")]
        if !v.specialPurposes.isEmpty {
            parts.append(count(v.specialPurposes.count, "special purpose", "special purposes"))
        }
        if !v.features.isEmpty { parts.append(count(v.features.count, "feature", "features")) }
        return parts.joined(separator: " · ")
    }

    /// "Consent for the 7 purposes below" under "Allow {name}".
    static func consentLine(_ v: GvlVendor) -> String {
        switch v.purposes.count {
        case 0: return "No consent purposes"
        case 1: return "Consent for the 1 purpose below"
        default: return "Consent for the \(v.purposes.count) purposes below"
        }
    }

    /// Up to two letters from the first two words: "Criteo SA" → "CS".
    static func initials(_ name: String) -> String {
        let words = name.split { !$0.isLetter }
        let letters = words.prefix(2).compactMap(\.first).map { String($0).uppercased() }
        return letters.isEmpty ? "?" : letters.joined()
    }

    /// GVL names have stray trailing spaces ("Magnite, Inc. ").
    static func name(_ v: GvlVendor) -> String {
        v.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// cookie → Cookie, web → Web storage, app → App storage, other values capitalized.
    static func storageType(_ t: String) -> String {
        switch t.lowercased() {
        case "cookie": return "Cookie"
        case "web": return "Web storage"
        case "app": return "App storage"
        default: return t.prefix(1).uppercased() + t.dropFirst()
        }
    }

    /// `*` means every site.
    static func domains(_ ds: [String]) -> String {
        ds.map { $0 == "*" ? "all sites" : $0 }.joined(separator: ", ")
    }

    /// What a storage item is for: opt-out marker, then the purposes it serves
    /// (real IAB ids, so they line up with the badges above), then the text.
    static func usedFor(_ item: VendorStorageItem) -> String {
        if item.optOut { return "Remembers your opt-out" }
        if !item.purposes.isEmpty {
            return (item.purposes.count == 1 ? "Purpose " : "Purposes ")
                + item.purposes.map(String.init).joined(separator: ", ")
        }
        if let d = item.description?.trimmingCharacters(in: .whitespacesAndNewlines), !d.isEmpty { return d }
        if !item.specialPurposes.isEmpty {
            return (item.specialPurposes.count == 1 ? "Special purpose " : "Special purposes ")
                + item.specialPurposes.map(String.init).joined(separator: ", ")
        }
        return "—"
    }

    /// The phone card's middle line: "Cookie · 13 months · criteo.com".
    static func storageLine(_ item: VendorStorageItem) -> String {
        var parts = [storageType(item.type), expires(seconds: item.maxAgeSeconds)]
        if item.cookieRefresh { parts.append("refreshed") }
        if !item.domains.isEmpty { parts.append(domains(item.domains)) }
        return parts.joined(separator: " · ")
    }

    /// Host + path without the scheme or a trailing slash.
    static func shortUrl(_ s: String) -> String {
        var out = s
        for p in ["https://", "http://"] where out.lowercased().hasPrefix(p) { out = String(out.dropFirst(p.count)) }
        while out.hasSuffix("/") { out.removeLast() }
        return out
    }
}

// MARK: - Device storage disclosure

/// One entry of a vendor's device storage disclosure (IAB TCF
/// `deviceStorageDisclosureUrl` JSON, or the edge's cached copy of it).
public struct VendorStorageItem: Equatable, Sendable {
    public let identifier: String
    public let type: String
    public let maxAgeSeconds: Int?
    public let cookieRefresh: Bool
    public let domains: [String]
    public let purposes: [Int]
    public let specialPurposes: [Int]
    public let description: String?
    public let optOut: Bool
}

enum VendorStorageParser {
    /// `{"disclosures":[…]}` → items. nil when the body is not that shape (so
    /// the caller tries the next source). `domain` may be a string or `domains`
    /// an array.
    static func parse(_ data: Data) -> [VendorStorageItem]? {
        guard let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = raw["disclosures"] as? [Any] else { return nil }
        func ints(_ any: Any?) -> [Int] { ((any as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue } }
        return list.compactMap { entry in
            guard let e = entry as? [String: Any] else { return nil }
            let id = (e["identifier"] as? String) ?? ""
            var domains = (e["domains"] as? [Any])?.compactMap { $0 as? String } ?? []
            if domains.isEmpty, let d = e["domain"] as? String, !d.isEmpty { domains = [d] }
            return VendorStorageItem(
                identifier: id.isEmpty ? "—" : id,
                type: (e["type"] as? String) ?? "",
                maxAgeSeconds: (e["maxAgeSeconds"] as? NSNumber)?.intValue,
                cookieRefresh: (e["cookieRefresh"] as? NSNumber)?.boolValue ?? false,
                domains: domains,
                purposes: ints(e["purposes"]),
                specialPurposes: ints(e["specialPurposes"]),
                description: e["description"] as? String,
                optOut: (e["optOut"] as? NSNumber)?.boolValue ?? false
            )
        }
    }
}

/// Loads a vendor's storage disclosure when its details page opens, and keeps
/// it for the session.
///
/// 1. `GET {apiBaseUrl}/v1/vendor-storage/{id}.js` — the edge's cached copy
///    (JSON body; `.js` so Cloudflare caches it).
/// 2. If that fails: the vendor's own `deviceStorageDisclosureUrl` (https only,
///    8 s, at most 512 KB) — apps have no CORS, so the direct fetch works.
/// 3. Both fail → `.failed`; the page shows the URL instead.
@MainActor
final class VendorStorageStore: ObservableObject {
    enum State: Equatable {
        case loading
        case loaded([VendorStorageItem])
        case failed
    }

    static let shared = VendorStorageStore()
    nonisolated static let maxBytes = 512 * 1024
    nonisolated static let timeout: TimeInterval = 8

    @Published private(set) var states: [String: State] = [:]

    private static func key(_ vendorId: Int, _ base: URL?) -> String { "\(base?.absoluteString ?? "-")|\(vendorId)" }

    func state(vendorId: Int, apiBaseUrl: URL?) -> State {
        states[Self.key(vendorId, apiBaseUrl)] ?? .loading
    }

    /// Starts the load unless it is cached or running. A failure is not cached:
    /// opening the page again retries.
    func load(vendorId: Int, disclosureUrl: String?, apiBaseUrl: URL?) {
        let key = Self.key(vendorId, apiBaseUrl)
        switch states[key] {
        case .loading?, .loaded?: return
        default: break
        }
        states[key] = .loading
        Task {
            let items = await Self.resolve(vendorId: vendorId, disclosureUrl: disclosureUrl,
                                           apiBaseUrl: apiBaseUrl, get: Self.fetch)
            states[key] = items.map(State.loaded) ?? .failed
        }
    }

    /// The edge first, then the vendor's own URL. Pure apart from `get`, so the
    /// order is testable.
    nonisolated static func resolve(
        vendorId: Int,
        disclosureUrl: String?,
        apiBaseUrl: URL?,
        get: (URL) async throws -> Data
    ) async -> [VendorStorageItem]? {
        if let base = apiBaseUrl {
            let url = base.appendingPathComponent("v1/vendor-storage/\(vendorId).js")
            if let data = try? await get(url), let items = VendorStorageParser.parse(data) { return items }
        }
        if let s = disclosureUrl, let url = URL(string: s), url.scheme?.lowercased() == "https",
           let data = try? await get(url), let items = VendorStorageParser.parse(data) {
            return items
        }
        return nil
    }

    private nonisolated static let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = timeout
        c.timeoutIntervalForResource = timeout
        return URLSession(configuration: c)
    }()

    enum FetchError: Error { case status(Int), tooLarge }

    /// GET with the 8 s limit; stops reading past 512 KB.
    nonisolated static func fetch(_ url: URL) async throws -> Data {
        var req = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: timeout)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let (bytes, response) = try await session.bytes(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        guard (200..<300).contains(status) else { throw FetchError.status(status) }
        if response.expectedContentLength > Int64(maxBytes) { throw FetchError.tooLarge }
        var data = Data()
        for try await b in bytes {
            data.append(b)
            if data.count > maxBytes { throw FetchError.tooLarge }
        }
        return data
    }
}

// MARK: - Theme

/// The Customize screen's colors: the system grouped backgrounds and text
/// colors (so it follows the app's light / dark mode), plus the publisher's
/// `primary` / `primary_text` for switches and the filled purpose badges.
struct VendorTheme {
    let primary: Color
    let primaryText: Color
    /// Hairlines, chip borders, check badges, count pills.
    var line: Color { Color.primary.opacity(0.12) }
    var line2: Color { Color.primary.opacity(0.2) }

    /// A primary that would vanish into the background (the default
    /// near-black #15171C in dark mode) falls back to the config's own
    /// text / background pair for that mode, so switches and badges stay
    /// visible.
    static func make(_ config: BannerConfig, scheme: ColorScheme) -> VendorTheme {
        let lum = luminance(config.primaryColor)
        if scheme == .dark && lum < 0.2 {
            return VendorTheme(primary: config.textDarkColor.swiftUIColor,
                               primaryText: config.backgroundDarkColor.swiftUIColor)
        }
        if scheme == .light && lum > 0.85 {
            return VendorTheme(primary: config.textColor.swiftUIColor,
                               primaryText: config.backgroundColor.swiftUIColor)
        }
        return VendorTheme(primary: config.primaryColor.swiftUIColor,
                           primaryText: config.primaryTextColor.swiftUIColor)
    }

    /// WCAG relative luminance, 0…1.
    static func luminance(_ c: ColorRGB) -> Double {
        func ch(_ v: UInt8) -> Double {
            let s = Double(v) / 255
            return s <= 0.03928 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b)
    }
}
