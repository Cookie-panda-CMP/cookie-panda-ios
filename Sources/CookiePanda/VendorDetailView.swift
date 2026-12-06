import SwiftUI

// MARK: - Small pieces

/// Initials on a `line` circle.
struct VendorInitialsBadge: View {
    let name: String
    let size: CGFloat
    let theme: VendorTheme

    var body: some View {
        Text(VendorFormat.initials(name))
            .font(.system(size: size * 0.36, weight: .bold))
            .foregroundColor(.primary)
            .frame(width: size, height: size)
            .background(Circle().fill(theme.line))
            .accessibilityHidden(true)
    }
}

/// Numbered purpose badge (filled = consent, outlined = legitimate interest)
/// or a check mark (special purposes, features).
struct VendorItemBadge: View {
    enum Kind { case consent(Int), legitimateInterest(Int), check }
    let kind: Kind
    let theme: VendorTheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        Group {
            switch kind {
            case .consent(let id):
                Text("\(id)").font(.system(size: 12, weight: .bold)).foregroundColor(theme.primaryText)
                    .frame(width: 22, height: 22).background(shape.fill(theme.primary))
            case .legitimateInterest(let id):
                Text("\(id)").font(.system(size: 12, weight: .bold)).foregroundColor(.primary)
                    .frame(width: 22, height: 22).overlay(shape.strokeBorder(theme.primary, lineWidth: 1.5))
            case .check:
                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundColor(.primary)
                    .frame(width: 22, height: 22).background(shape.fill(theme.line))
            }
        }
        .accessibilityHidden(true)
    }
}

struct VendorCountPill: View {
    let count: Int
    let theme: VendorTheme

    var body: some View {
        Text("\(count)")
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.primary)
            .padding(.horizontal, 7)
            .frame(minWidth: 20, minHeight: 20)
            .background(Capsule().fill(theme.line))
    }
}

/// A details-page card: caption (+ count pill), optional note, content.
struct VendorCard<Content: View>: View {
    var title: String?
    var count: Int?
    var note: String?
    let theme: VendorTheme
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title.uppercased())
                            .font(.system(size: 12, weight: .bold))
                            .tracking(0.96)
                            .foregroundColor(.secondary)
                            .accessibilityAddTraits(.isHeader)
                        if let count { VendorCountPill(count: count, theme: theme) }
                        Spacer(minLength: 0)
                    }
                    if let note {
                        Text(note).font(.system(size: 12, weight: .medium)).foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground)))
    }
}

/// Chips that wrap onto as many lines as they need.
@available(iOS 16.0, *)
struct VendorChipFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, width: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            let w = min(s.width, maxW)
            if x > 0 && x + w > maxW { y += rowH + spacing; x = 0; rowH = 0 }
            x += w + spacing
            rowH = max(rowH, s.height)
            width = max(width, x - spacing)
        }
        return CGSize(width: proposal.width ?? width, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            let w = min(s.width, bounds.width)
            if x > bounds.minX && x + w > bounds.maxX { y += rowH + spacing; x = bounds.minX; rowH = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: w, height: s.height))
            x += w + spacing
            rowH = max(rowH, s.height)
        }
    }
}

// MARK: - Vendor list row

/// One vendor in the list: badge, name + summary, (LI tag if it fits),
/// chevron, consent switch. Tapping anywhere but the switch opens the
/// details page. In consent-li mode an LI vendor gets its legitimate-interest
/// switch on a second line.
struct VendorRow: View {
    let vendor: GvlVendor
    let theme: VendorTheme
    @Binding var consent: Bool
    let showLI: Bool
    @Binding var li: Bool
    let onOpen: () -> Void

    private var name: String { VendorFormat.name(vendor) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button(action: onOpen) {
                    HStack(spacing: 12) {
                        VendorInitialsBadge(name: name, size: 40, theme: theme)
                        VStack(alignment: .leading, spacing: 3) {
                            nameLine
                            Text(VendorFormat.summary(vendor))
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(.tertiaryLabel))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Shows what \(name) does with your data")
                Toggle("", isOn: $consent)
                    .labelsHidden()
                    .tint(theme.primary)
                    .accessibilityLabel("Allow \(name)")
            }
            if showLI {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Legitimate interest").font(.system(size: 14, weight: .medium))
                        Text("On unless you object").font(.system(size: 12)).foregroundColor(.secondary)
                    }
                    Spacer(minLength: 4)
                    Toggle("", isOn: $li)
                        .labelsHidden()
                        .tint(theme.primary)
                        .accessibilityLabel("Legitimate interest for \(name)")
                }
                .padding(.leading, 52)
            }
        }
        .padding(.vertical, 4)
    }

    /// The "Legitimate interest" tag only when it fits next to the name.
    @ViewBuilder private var nameLine: some View {
        let title = Text(name).font(.system(size: 17, weight: .semibold)).foregroundColor(.primary)
        if !vendor.legIntPurposes.isEmpty, #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { title.lineLimit(1); liTag }
                title.lineLimit(2)
            }
        } else {
            title.lineLimit(2)
        }
    }

    private var liTag: some View {
        Text("Legitimate interest")
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.secondary)
            .lineLimit(1)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .overlay(Capsule().strokeBorder(theme.line2, lineWidth: 1.5))
            .fixedSize()
    }
}

// MARK: - Vendor details page

/// Everything the GVL says about one vendor, on its own pushed page: consent
/// (and LI) switches bound to the same state as the list, the purposes by real
/// IAB id, special purposes, features, special features, storage + retention,
/// data categories, the device storage disclosure (loaded lazily) and the
/// privacy policy / legitimate-interest claim links.
struct VendorDetailView: View {
    let vendor: GvlVendor
    let names: GvlNames
    let theme: VendorTheme
    let locale: String
    let apiBaseUrl: URL?
    @Binding var consent: Bool
    let showLI: Bool
    @Binding var li: Bool
    let withLI: Bool

    @ObservedObject private var store = VendorStorageStore.shared

    /// Storage items listed before "+ n more".
    static let maxStorageItems = 40

    private var name: String { VendorFormat.name(vendor) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                switches
                purposeCards
                storageCard
                if !vendor.dataDeclaration.isEmpty { dataCard }
                disclosureCard
                links
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.load(vendorId: vendor.id, disclosureUrl: vendor.deviceStorageDisclosureUrl, apiBaseUrl: apiBaseUrl)
        }
    }

    // MARK: header + switches

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VendorInitialsBadge(name: name, size: 56, theme: theme)
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(.system(size: 22, weight: .bold)).foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(VendorFormat.subline(vendor)).font(.system(size: 13)).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 4)
    }

    private var switches: some View {
        VStack(spacing: 0) {
            switchRow(title: "Allow \(name)", sub: VendorFormat.consentLine(vendor), isOn: $consent,
                      a11y: "Allow \(name)")
            if showLI {
                Rectangle().fill(theme.line).frame(height: 1).padding(.leading, 16)
                switchRow(title: "Legitimate interest", sub: "On unless you object", isOn: $li,
                          a11y: "Legitimate interest for \(name)")
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground)))
    }

    private func switchRow(title: String, sub: String, isOn: Binding<Bool>, a11y: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 17, weight: .semibold)).foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(sub).font(.system(size: 13)).foregroundColor(.secondary)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: isOn).labelsHidden().tint(theme.primary).accessibilityLabel(a11y)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: purposes / special purposes / features

    private func purposeName(_ id: Int) -> String {
        names.purposes[id] ?? TCFCatalog.purposes.first { $0.id == id }?.name ?? "Purpose \(id)"
    }

    private func specialFeatureName(_ id: Int) -> String {
        names.specialFeatures[id] ?? TCFCatalog.specialFeatures.first { $0.id == id }?.name ?? "Special feature \(id)"
    }

    private func itemList(_ items: [(VendorItemBadge.Kind, String)]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 12) {
                    VendorItemBadge(kind: item.0, theme: theme)
                    Text(item.1)
                        .font(.system(size: 15))
                        .foregroundColor(.primary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 1)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 5)
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder private var purposeCards: some View {
        if !vendor.purposes.isEmpty {
            VendorCard(title: "Asks your consent for", count: vendor.purposes.count, theme: theme) {
                itemList(vendor.purposes.map { (.consent($0), purposeName($0)) })
            }
        }
        if !vendor.legIntPurposes.isEmpty {
            VendorCard(title: "Legitimate interest", count: vendor.legIntPurposes.count,
                       note: withLI ? "You can object" : nil, theme: theme) {
                itemList(vendor.legIntPurposes.map { (.legitimateInterest($0), purposeName($0)) })
            }
        }
        if !vendor.specialPurposes.isEmpty {
            VendorCard(title: "Always on", count: vendor.specialPurposes.count,
                       note: "Special purposes · you can't switch these off", theme: theme) {
                itemList(vendor.specialPurposes.map {
                    (.check, names.specialPurposes[$0] ?? "Special purpose \($0)")
                })
            }
        }
        if !vendor.features.isEmpty {
            VendorCard(title: "Features it uses", count: vendor.features.count, theme: theme) {
                itemList(vendor.features.map { (.check, names.features[$0] ?? "Feature \($0)") })
            }
        }
        if !vendor.specialFeatures.isEmpty {
            VendorCard(title: "Special features", count: vendor.specialFeatures.count,
                       note: "Only with your opt-in above", theme: theme) {
                itemList(vendor.specialFeatures.map { (.check, specialFeatureName($0)) })
            }
        }
    }

    // MARK: storage on this device

    private var storageCard: some View {
        VendorCard(title: "Storage on this device", theme: theme) {
            HStack(alignment: .top, spacing: 0) {
                cookieStat.frame(maxWidth: .infinity, alignment: .leading)
                Rectangle().fill(theme.line).frame(width: 2).padding(.horizontal, 12)
                retentionStat.frame(maxWidth: .infinity, alignment: .leading)
            }
            .fixedSize(horizontal: false, vertical: true)
            Rectangle().fill(theme.line).frame(height: 2).padding(.vertical, 2)
            VStack(spacing: 8) {
                fact("Uses cookies", vendor.usesCookies ? "Yes" : "No")
                if vendor.usesCookies { fact("Refreshes cookies", vendor.cookieRefresh ? "Yes" : "No") }
                fact("Other storage (not cookies)", vendor.usesNonCookieAccess ? "Yes" : "No")
                ForEach(vendor.purposeRetention.sorted { $0.key < $1.key }, id: \.key) { id, days in
                    fact("Kept for \(purposeName(id))", VendorFormat.count(days, "day", "days"))
                }
                ForEach(vendor.specialPurposeRetention.sorted { $0.key < $1.key }, id: \.key) { id, days in
                    fact("Kept for \(names.specialPurposes[id] ?? "Special purpose \(id)")",
                         VendorFormat.count(days, "day", "days"))
                }
            }
        }
    }

    @ViewBuilder private var cookieStat: some View {
        if let d = VendorFormat.cookieDays(vendor) {
            let p = VendorFormat.durationParts(days: d)
            stat(value: p.value, unit: p.unit, label: "Cookies last up to \(VendorFormat.count(d, "day", "days"))")
        } else if vendor.usesCookies {
            stat(value: "Session", unit: nil, label: "Cookies end with the session")
        } else {
            stat(value: "No cookies", unit: nil, label: "Cookies")
        }
    }

    @ViewBuilder private var retentionStat: some View {
        if let r = vendor.stdRetention, r > 0 {
            stat(value: "\(r)", unit: r == 1 ? "day" : "days", label: "Keeps your data")
        } else {
            stat(value: "Not stated", unit: nil, label: "Keeps your data")
        }
    }

    private func stat(value: String, unit: String?, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: unit == nil ? 20 : 30, weight: .bold))
                    .foregroundColor(.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
                if let unit { Text(unit).font(.system(size: 15)).foregroundColor(.secondary) }
            }
            Text(label).font(.system(size: 12)).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func fact(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label).font(.system(size: 15)).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(value).font(.system(size: 15)).foregroundColor(.primary)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: data categories

    private var dataCard: some View {
        let chips = vendor.dataDeclaration.map { names.dataCategories[$0] ?? "Category \($0)" }
        return VendorCard(title: "Data it collects", count: chips.count, theme: theme) {
            if #available(iOS 16.0, *) {
                VendorChipFlow(spacing: 8) { ForEach(chips, id: \.self) { chip($0) } }
            } else {
                VStack(alignment: .leading, spacing: 8) { ForEach(chips, id: \.self) { chip($0) } }
            }
        }
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundColor(.primary)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Capsule().fill(Color(.systemGroupedBackground)))
            .overlay(Capsule().strokeBorder(theme.line2, lineWidth: 1.5))
    }

    // MARK: device storage disclosure

    private var storageState: VendorStorageStore.State {
        store.state(vendorId: vendor.id, apiBaseUrl: apiBaseUrl)
    }

    private var disclosureCard: some View {
        let state = storageState
        var count: Int?
        if case .loaded(let items) = state { count = items.count }
        return VendorCard(title: "What it stores on your device", count: count,
                          note: count != nil && count! > 0 ? "From \(name)'s device storage disclosure" : nil,
                          theme: theme) {
            switch state {
            case .loading:
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Loading what it stores…").font(.system(size: 15)).foregroundColor(.secondary)
                }
                .padding(.vertical, 4)
            case .loaded(let items) where items.isEmpty:
                Text("No storage items declared.").font(.system(size: 15)).foregroundColor(.secondary)
            case .loaded(let items):
                VStack(spacing: 8) {
                    ForEach(Array(items.prefix(Self.maxStorageItems).enumerated()), id: \.offset) { _, item in
                        storageItem(item)
                    }
                }
                if items.count > Self.maxStorageItems {
                    moreLink(items.count - Self.maxStorageItems)
                }
            case .failed:
                VStack(alignment: .leading, spacing: 6) {
                    Text("Couldn't load the storage list.").font(.system(size: 15)).foregroundColor(.primary)
                    if let s = vendor.deviceStorageDisclosureUrl, let url = URL(string: s) {
                        Link(destination: url) {
                            Text(VendorFormat.shortUrl(s) + " ↗")
                                .font(.system(size: 14))
                                .foregroundColor(theme.primary)
                                .multilineTextAlignment(.leading)
                        }
                    }
                }
            }
        }
    }

    private func storageItem(_ item: VendorStorageItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.identifier)
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .foregroundColor(.primary)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color(.systemGroupedBackground)))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(theme.line, lineWidth: 1))
            Text(VendorFormat.storageLine(item)).font(.system(size: 14)).foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Used for: \(VendorFormat.usedFor(item))").font(.system(size: 13)).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(.systemGroupedBackground)))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func moreLink(_ more: Int) -> some View {
        if let s = vendor.deviceStorageDisclosureUrl, let url = URL(string: s) {
            Link(destination: url) {
                Text("+ \(more) more — see the full list ↗").font(.system(size: 14, weight: .medium))
                    .foregroundColor(theme.primary)
            }
        } else {
            Text("+ \(more) more").font(.system(size: 14)).foregroundColor(.secondary)
        }
    }

    // MARK: links

    @ViewBuilder private var links: some View {
        let privacy = vendor.privacyUrl(locale: locale).flatMap { URL(string: $0) }
        let legInt = vendor.legIntUrl(locale: locale).flatMap { URL(string: $0) }
        if privacy != nil || legInt != nil {
            VStack(spacing: 0) {
                if let privacy { linkRow("Privacy policy", privacy) }
                if privacy != nil && legInt != nil {
                    Rectangle().fill(theme.line).frame(height: 1).padding(.leading, 16)
                }
                if let legInt { linkRow("Legitimate interest claim", legInt) }
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground)))
        }
    }

    /// Opens in the system browser.
    private func linkRow(_ title: String, _ url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 17, weight: .semibold)).foregroundColor(.primary)
                    Text(VendorFormat.shortUrl(url.absoluteString)).font(.system(size: 13))
                        .foregroundColor(.secondary).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right").font(.system(size: 14, weight: .semibold))
                    .foregroundColor(theme.primary)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(title), opens in the browser")
    }
}
