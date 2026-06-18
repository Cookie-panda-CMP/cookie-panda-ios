import SwiftUI

/// TCF v2.2 "layer 2" — the granular preferences screen reachable from the
/// banner's Customize button: the 11 IAB purposes (tap a row to disclose its
/// description), special features (opt-in), and the searchable vendor list. Save
/// returns the chosen purposes / special features / vendor ids.
public struct CustomizeView: View {
    let config: BannerConfig
    let vendors: [GvlVendor]
    let onSave: (_ purposes: Set<Int>, _ specialFeatures: Set<Int>, _ vendors: Set<Int>) -> Void
    let onAcceptAll: () -> Void
    let onClose: () -> Void

    @State private var purposeOn: Set<Int>
    @State private var sfOn: Set<Int> = []
    @State private var vendorOn: Set<Int>
    @State private var expanded: Set<Int> = []

    public init(
        config: BannerConfig,
        vendors: [GvlVendor],
        onSave: @escaping (Set<Int>, Set<Int>, Set<Int>) -> Void,
        onAcceptAll: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.config = config
        self.vendors = vendors
        self.onSave = onSave
        self.onAcceptAll = onAcceptAll
        self.onClose = onClose
        _purposeOn = State(initialValue: Set(TCFCatalog.purposes.map(\.id)))   // purposes default ON
        _vendorOn = State(initialValue: Set(vendors.map(\.id)))                 // vendors default ON
    }

    private var primary: Color { config.primaryColor.swiftUIColor }

    public var body: some View {
        NavigationView {
            List {
                Section(header: Text("Purposes")) {
                    ForEach(TCFCatalog.purposes) { p in
                        purposeRow(p, set: $purposeOn)
                    }
                }
                Section(header: Text("Special features (off by default)")) {
                    ForEach(TCFCatalog.specialFeatures) { f in
                        purposeRow(f, set: $sfOn, idOffset: 1000)
                    }
                }
                Section {
                    NavigationLink {
                        VendorListView(vendors: vendors, selection: $vendorOn, tint: primary)
                    } label: {
                        HStack {
                            Text("Vendors")
                            Spacer()
                            Text("\(vendorOn.count)/\(vendors.count)").foregroundColor(.secondary)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Privacy preferences")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", action: onClose)
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 10) {
                    Button("Save choices") { onSave(purposeOn, sfOn, vendorOn) }
                        .buttonStyle(.bordered).controlSize(.large).tint(primary)
                        .frame(maxWidth: .infinity)
                    Button("Accept all", action: onAcceptAll)
                        .buttonStyle(.borderedProminent).controlSize(.large).tint(primary)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(.regularMaterial)
            }
        }
        .navigationViewStyle(.stack)
        .tint(primary) // monochrome accents (Close, links, chevrons) — not system blue
    }

    @ViewBuilder
    private func purposeRow(_ p: ConsentPurpose, set: Binding<Set<Int>>, idOffset: Int = 0) -> some View {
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
                    HStack(spacing: 6) {
                        Text(p.name).font(.subheadline).foregroundColor(.primary)
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.secondary)
                            .rotationEffect(.degrees(isOpen ? 180 : 0))
                        Spacer(minLength: 0)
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
