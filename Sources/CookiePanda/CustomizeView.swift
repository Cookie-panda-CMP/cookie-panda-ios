import SwiftUI

/// TCF v2.2 "layer 2" — the granular preferences screen reachable from the
/// banner's Customize button: the 11 IAB purposes (tap a row to disclose its
/// description + illustrations), special features (opt-in), and the searchable
/// vendor list. In consent-li mode each LI-eligible purpose and LI-declaring
/// vendor also gets an OBJECT toggle. Save returns the chosen purposes / special
/// features / vendor ids plus the LI-established sets.
public struct CustomizeView: View {
    let config: BannerConfig
    let vendors: [GvlVendor]
    /// GVL id→name maps for the per-vendor disclosure (#15/#19/#28).
    var names: GvlNames = GvlNames()
    /// consent-li mode: render the legitimate-interest OBJECT controls.
    let withLI: Bool
    /// Push straight to the vendor list on appear — how the layer-1 "See our N
    /// vendors" link lands here (TCF v2.2 policy check #6).
    let openVendorList: Bool
    let onSave: (_ purposes: Set<Int>, _ specialFeatures: Set<Int>, _ vendors: Set<Int>,
                 _ purposeLI: Set<Int>, _ vendorLI: Set<Int>) -> Void
    let onAcceptAll: () -> Void
    let onClose: () -> Void

    // TCF v2.2 policy (validator check #21): nothing is pre-ticked for consent —
    // every purpose / special feature / vendor starts OFF and only "Accept all"
    // turns them on. Legitimate interest is the inverse (opt-out): it starts
    // ESTABLISHED and the user objects by switching it off.
    @State private var purposeOn: Set<Int> = []
    @State private var sfOn: Set<Int> = []
    @State private var vendorOn: Set<Int> = []
    @State private var purposeLIOn: Set<Int> = []
    @State private var vendorLIOn: Set<Int> = []
    @State private var expanded: Set<Int> = []
    @State private var vendorListActive = false
    @State private var liPrimed = false

    public init(
        config: BannerConfig,
        vendors: [GvlVendor],
        names: GvlNames = GvlNames(),
        withLI: Bool = false,
        openVendorList: Bool = false,
        onSave: @escaping (Set<Int>, Set<Int>, Set<Int>, Set<Int>, Set<Int>) -> Void,
        onAcceptAll: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.config = config
        self.vendors = vendors
        self.names = names
        self.withLI = withLI
        self.openVendorList = openVendorList
        self.onSave = onSave
        self.onAcceptAll = onAcceptAll
        self.onClose = onClose
    }

    private var primary: Color { config.primaryColor.swiftUIColor }

    /// LI-eligible purposes that at least one disclosed vendor actually declares —
    /// the only ones that get an object toggle.
    private var liPurposes: Set<Int> {
        guard withLI else { return [] }
        return Set(TCFCatalog.liEligiblePurposes.filter { id in
            vendors.contains { $0.legIntPurposes.contains(id) }
        })
    }

    /// Vendors that declare an LI-eligible purpose — the only ones that get an
    /// object toggle, and the default LI-established set on accept-all.
    private var liVendors: Set<Int> {
        guard withLI else { return [] }
        return Set(vendors.filter { !$0.legIntPurposes.filter(TCFCatalog.liEligiblePurposes.contains).isEmpty }.map(\.id))
    }

    public var body: some View {
        NavigationView {
            List {
                if withLI {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(Self.legitimateInterestNote)
                                .font(.caption).foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack {
                                Button("Object to all LI") { purposeLIOn = []; vendorLIOn = [] }
                                    .font(.caption).tint(primary)
                                Text("·").foregroundColor(.secondary)
                                Button("Allow all LI") { purposeLIOn = liPurposes; vendorLIOn = liVendors }
                                    .font(.caption).tint(primary)
                            }
                        }
                    }
                }
                Section(header: Text("Purposes")) {
                    ForEach(TCFCatalog.purposes) { p in
                        purposeRow(p, set: $purposeOn, counts: vendorCounts(for: p.id))
                    }
                }
                Section(header: Text("Special features (off by default)")) {
                    ForEach(TCFCatalog.specialFeatures) { f in
                        purposeRow(f, set: $sfOn, idOffset: 1000)
                    }
                }
                Section {
                    NavigationLink(
                        isActive: $vendorListActive,
                        destination: {
                            VendorListView(vendors: vendors, names: names, selection: $vendorOn,
                                           withLI: withLI, liSelection: $vendorLIOn,
                                           liVendorIds: liVendors, tint: primary)
                        },
                        label: {
                            HStack {
                                Text("Vendors")
                                Spacer()
                                Text("\(vendorOn.count)/\(vendors.count)").foregroundColor(.secondary)
                            }
                        }
                    )
                }
                if !withLI {
                    // TCF v2.2 policy checks #18/#22/#23/#26 — with no LI claimed,
                    // state the consent-only position explicitly next to the list.
                    Section {
                        Text(Self.consentOnlyStatement)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .onAppear {
                if openVendorList { vendorListActive = true }
                // LI is opt-out: seed every eligible purpose/vendor as established.
                if withLI && !liPrimed {
                    purposeLIOn = liPurposes
                    vendorLIOn = liVendors
                    liPrimed = true
                }
            }
            .navigationTitle("Privacy preferences")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", action: onClose)
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    // TCF v2.2: disclose the CMP's own signal storage, named (#30).
                    Text(Self.storageDisclosure)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Button("Save choices") { onSave(purposeOn, sfOn, vendorOn, purposeLIOn, vendorLIOn) }
                            .buttonStyle(.bordered).controlSize(.large).tint(primary)
                            .frame(maxWidth: .infinity)
                        Button("Accept all", action: onAcceptAll)
                            .buttonStyle(.borderedProminent).controlSize(.large).tint(primary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(.regularMaterial)
            }
        }
        .navigationViewStyle(.stack)
        .tint(primary) // monochrome accents (Close, links, chevrons) — not system blue
    }

    /// TCF v2.2 policy check #25 — how many disclosed vendors seek consent for a
    /// purpose and how many rely on legitimate interest. Empty until the GVL
    /// lands (never render a bare "0 vendors" while it is still loading).
    private func vendorCounts(for purposeId: Int) -> String {
        guard !vendors.isEmpty else { return "" }
        let consent = vendors.filter { $0.purposes.contains(purposeId) }.count
        let li = vendors.filter { $0.legIntPurposes.contains(purposeId) }.count
        var out = "\(consent) vendor\(consent == 1 ? "" : "s") seek consent"
        if li > 0 { out += ", \(li) rely on legitimate interest" }
        return out
    }

    /// consent-li transparency note (validator checks #18/#22/#23/#26): explain
    /// the opt-out model and where to object.
    static let legitimateInterestNote =
        "Some vendors process a limited set of your data under legitimate "
        + "interest instead of asking for consent — permitted only for "
        + "measurement, audience insight and service-improvement purposes. It is "
        + "active by default; use the “Legit. interest” toggles to object."

    /// Shown only in consent-only mode (no LI claimed at all).
    public static let consentOnlyStatement =
        "No processing here relies on legitimate interest. Every purpose and "
        + "vendor above is requested on the basis of your consent alone, so "
        + "nothing happens unless you switch it on and there is no "
        + "legitimate-interest processing for you to object to."

    /// TCF v2.2 policy check #30 — the CMP must disclose its own storage, named.
    static let storageDisclosure =
        "Cookie Panda stores your consent in this app's storage under the "
        + "standard IAB TCF keys (IABTCF_TCString, IABTCF_gdprApplies and the "
        + "other IABTCF_* entries) for up to 12 months, not refreshed without a "
        + "new choice, so your decision is remembered on this device."

    @ViewBuilder
    private func purposeRow(
        _ p: ConsentPurpose,
        set: Binding<Set<Int>>,
        idOffset: Int = 0,
        counts: String = ""
    ) -> some View {
        let key = p.id + idOffset
        let isOpen = expanded.contains(key)
        // Policy Appendix B(b) / check #15 wants the STANDARD text. The GVL is the
        // only authoritative copy of it, so prefer what we fetched and treat the
        // bundled catalog as an offline fallback — bundling alone is how Special
        // Feature 2's name went stale when GVL v172 renamed it.
        let isSpecialFeature = idOffset != 0
        let liveName = (isSpecialFeature ? names.specialFeatures[p.id] : names.purposes[p.id]) ?? p.name
        let liveDetail = (isSpecialFeature ? names.specialFeatureDescriptions[p.id] : names.purposeDescriptions[p.id]) ?? p.detail
        let liveIllustrations = (isSpecialFeature ? names.specialFeatureIllustrations[p.id] : names.purposeIllustrations[p.id]) ?? p.illustrations
        let showLI = withLI && idOffset == 0 && liPurposes.contains(p.id)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                // Tap the name (+ chevron) to disclose the full IAB description +
                // illustrations — no repeated "Show more" button on every row.
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if isOpen { expanded.remove(key) } else { expanded.insert(key) }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(liveName).font(.subheadline).foregroundColor(.primary)
                            Image(systemName: "chevron.down")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(.secondary)
                                .rotationEffect(.degrees(isOpen ? 180 : 0))
                            Spacer(minLength: 0)
                        }
                        // Per-purpose legal-basis counts (TCF v2.2 check #25).
                        if !counts.isEmpty {
                            Text(counts).font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if showLI {
                    // Dual controls: consent (opt-in, off) + legitimate interest
                    // (opt-out, on until objected).
                    HStack(spacing: 12) {
                        labelledToggle("Consent", member(set, p.id))
                        labelledToggle("Legit. interest", member($purposeLIOn, p.id))
                    }
                } else {
                    Toggle("", isOn: member(set, p.id))
                        .labelsHidden()
                        .tint(primary)
                }
            }
            if isOpen {
                Text(liveDetail).font(.caption).foregroundColor(.secondary)
                // TCF v2.2 policy check #15 — standard illustrations for the purpose.
                ForEach(Array(liveIllustrations.enumerated()), id: \.offset) { _, ex in
                    Label { Text(ex).font(.caption2).foregroundColor(.secondary) }
                    icon: { Image(systemName: "circle.fill").font(.system(size: 4)).foregroundColor(.secondary) }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func labelledToggle(_ cap: String, _ on: Binding<Bool>) -> some View {
        VStack(spacing: 3) {
            Text(cap).font(.system(size: 9, weight: .semibold)).foregroundColor(.secondary)
            Toggle("", isOn: on).labelsHidden().tint(primary).scaleEffect(0.85)
        }
    }

    private func member(_ set: Binding<Set<Int>>, _ id: Int) -> Binding<Bool> {
        Binding(
            get: { set.wrappedValue.contains(id) },
            set: { on in if on { set.wrappedValue.insert(id) } else { set.wrappedValue.remove(id) } }
        )
    }
}

/// Searchable per-vendor consent list. In consent-li mode each LI-declaring
/// vendor also shows an OBJECT toggle (opt-out, on until objected).
struct VendorListView: View {
    let vendors: [GvlVendor]
    var names: GvlNames = GvlNames()
    @Binding var selection: Set<Int>
    let withLI: Bool
    @Binding var liSelection: Set<Int>
    let liVendorIds: Set<Int>
    let tint: Color
    @State private var query = ""

    private var filtered: [GvlVendor] {
        query.isEmpty ? vendors : vendors.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        List {
            Section {
                Button("Allow all") { selection = Set(vendors.map(\.id)) }
                Button("Allow none") { selection = [] }
                if withLI {
                    Button("Object to all LI") { liSelection = [] }
                    Button("Allow all LI") { liSelection = liVendorIds }
                }
            }
            Section(header: Text("\(vendors.count) IAB-registered vendors")) {
                ForEach(filtered) { v in
                    VStack(alignment: .leading, spacing: 4) {
                        if withLI && liVendorIds.contains(v.id) {
                            HStack {
                                Text(v.name).font(.subheadline)
                                Spacer()
                                liDual("Consent", member($selection, v.id))
                                liDual("Legit. interest", member($liSelection, v.id))
                            }
                        } else {
                            Toggle(isOn: member($selection, v.id)) {
                                Text(v.name).font(.subheadline)
                            }
                            .tint(tint)
                        }
                        // TCF v2.2 vendor disclosures (#17/#24/#27/#28): legal
                        // bases, device storage duration, retention, data
                        // categories — straight off the GVL entry.
                        let meta = v.disclosure(names: names)
                        if !meta.isEmpty {
                            Text(meta)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        // Tappable links: privacy policy (#19), the vendor's
                        // legitimate-interest explanation (#26) and its
                        // additional storage disclosure (#24). privacyUrl()
                        // resolves urls[langId].privacy and falls back to the
                        // deprecated policyUrl.
                        if let url = v.privacyUrl(), let link = URL(string: url) {
                            Link("Privacy policy", destination: link).font(.caption)
                        }
                        if let url = v.legIntUrl(), let link = URL(string: url) {
                            Link("Legitimate-interest disclosure", destination: link).font(.caption)
                        }
                        if let url = v.deviceStorageDisclosureUrl, let link = URL(string: url) {
                            Link("Storage disclosure", destination: link).font(.caption)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $query, prompt: "Search vendors")
        .navigationTitle("Vendors")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func liDual(_ cap: String, _ on: Binding<Bool>) -> some View {
        VStack(spacing: 3) {
            Text(cap).font(.system(size: 9, weight: .semibold)).foregroundColor(.secondary)
            Toggle("", isOn: on).labelsHidden().tint(tint).scaleEffect(0.85)
        }
    }

    private func member(_ set: Binding<Set<Int>>, _ id: Int) -> Binding<Bool> {
        Binding(
            get: { set.wrappedValue.contains(id) },
            set: { on in if on { set.wrappedValue.insert(id) } else { set.wrappedValue.remove(id) } }
        )
    }
}
