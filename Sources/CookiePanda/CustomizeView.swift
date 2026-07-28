import SwiftUI

/// TCF v2.2 "layer 2" — the granular preferences screen reachable from the
/// banner's Customize button: the 11 IAB purposes (tap a row to disclose its
/// description), special features (opt-in), and the searchable vendor list. Save
/// returns the chosen purposes / special features / vendor ids.
public struct CustomizeView: View {
    let config: BannerConfig
    let vendors: [GvlVendor]
    /// Push straight to the vendor list on appear — how the layer-1 "See our N
    /// vendors" link lands here (TCF v2.2 policy check #6).
    let openVendorList: Bool
    let onSave: (_ purposes: Set<Int>, _ specialFeatures: Set<Int>, _ vendors: Set<Int>) -> Void
    let onAcceptAll: () -> Void
    let onClose: () -> Void

    // TCF v2.2 policy (validator check #21): nothing is pre-ticked. Consent must
    // be an affirmative act, so every purpose / special feature / vendor starts
    // OFF and only "Accept all" turns them all on.
    @State private var purposeOn: Set<Int> = []
    @State private var sfOn: Set<Int> = []
    @State private var vendorOn: Set<Int> = []
    @State private var expanded: Set<Int> = []
    @State private var vendorListActive = false

    public init(
        config: BannerConfig,
        vendors: [GvlVendor],
        openVendorList: Bool = false,
        onSave: @escaping (Set<Int>, Set<Int>, Set<Int>) -> Void,
        onAcceptAll: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.config = config
        self.vendors = vendors
        self.openVendorList = openVendorList
        self.onSave = onSave
        self.onAcceptAll = onAcceptAll
        self.onClose = onClose
    }

    private var primary: Color { config.primaryColor.swiftUIColor }

    public var body: some View {
        NavigationView {
            List {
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
                            VendorListView(vendors: vendors, selection: $vendorOn, tint: primary)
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
                // TCF v2.2 policy checks #18/#22/#23/#26 — the right to object
                // to legitimate-interest processing. Cookie Panda is
                // consent-only, so instead of leaving those checks unevidenced
                // we state the position explicitly, right next to the vendor
                // list it applies to.
                Section {
                    Text(Self.legitimateInterestStatement)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .listStyle(.insetGrouped)
            .onAppear { if openVendorList { vendorListActive = true } }
            .navigationTitle("Privacy preferences")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", action: onClose)
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    // TCF v2.2: disclose the CMP's own signal storage (#30).
                    Text(Self.storageDisclosure)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Button("Save choices") { onSave(purposeOn, sfOn, vendorOn) }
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

    /// TCF v2.2 policy checks #18/#22/#23/#26 — legitimate interest.
    ///
    /// Cookie Panda makes no legitimate-interest claims: every TC string we
    /// emit has empty LI bitfields. A vendor's own GVL entry may still declare
    /// LI purposes (and we show them on the vendor row, per check #17), so the
    /// wording says we do not *act* on them rather than that they don't exist.
    public static let legitimateInterestStatement =
        "No processing here relies on legitimate interest. Every purpose and "
        + "vendor above is requested on the basis of your consent alone, so "
        + "nothing happens unless you switch it on and there is no "
        + "legitimate-interest processing for you to object to. Where a "
        + "vendor's IAB entry lists legitimate-interest purposes we do not act "
        + "on them: we ask for your consent instead and send no "
        + "legitimate-interest signal."

    /// TCF v2.2 policy check #30 — the CMP must disclose its own storage.
    static let storageDisclosure =
        "Cookie Panda stores your consent choices in this device's storage for up to "
        + "12 months (not refreshed without a new choice), so your decision is "
        + "remembered in this app."

    @ViewBuilder
    private func purposeRow(
        _ p: ConsentPurpose,
        set: Binding<Set<Int>>,
        idOffset: Int = 0,
        counts: String = ""
    ) -> some View {
        let key = p.id + idOffset
        let isOpen = expanded.contains(key)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                // Tap the name (+ chevron) to disclose the full IAB description —
                // no repeated "Show more" button cluttering every row.
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if isOpen { expanded.remove(key) } else { expanded.insert(key) }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(p.name).font(.subheadline).foregroundColor(.primary)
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
                Toggle("", isOn: member(set, p.id))
                    .labelsHidden()
                    .tint(primary)
            }
            if isOpen {
                Text(p.detail).font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func member(_ set: Binding<Set<Int>>, _ id: Int) -> Binding<Bool> {
        Binding(
            get: { set.wrappedValue.contains(id) },
            set: { on in if on { set.wrappedValue.insert(id) } else { set.wrappedValue.remove(id) } }
        )
    }
}

/// Searchable per-vendor consent list.
struct VendorListView: View {
    let vendors: [GvlVendor]
    @Binding var selection: Set<Int>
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
            }
            Section(header: Text("\(vendors.count) IAB-registered vendors")) {
                ForEach(filtered) { v in
                    VStack(alignment: .leading, spacing: 4) {
                        Toggle(isOn: Binding(
                            get: { selection.contains(v.id) },
                            set: { on in if on { selection.insert(v.id) } else { selection.remove(v.id) } }
                        )) {
                            Text(v.name).font(.subheadline)
                        }
                        .tint(tint)
                        // TCF v2.2 vendor disclosures (#17/#24/#27/#28): legal
                        // bases, device storage duration, retention, data
                        // categories — straight off the GVL entry.
                        let meta = v.disclosure
                        if !meta.isEmpty {
                            Text(meta)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let url = v.policyUrl, let link = URL(string: url) {
                            Link("Privacy policy", destination: link).font(.caption)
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
}
