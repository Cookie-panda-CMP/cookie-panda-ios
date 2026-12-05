import SwiftUI

/// iOS consent banner — a monochrome bottom sheet (the Cookie Panda mobile
/// design): title + message, filled Accept, outlined Reject, powered-by.
public struct CookiePandaBannerView: View {
    let config: BannerConfig
    /// Number of disclosed GVL vendors, interpolated into the layer-1
    /// disclosure and the vendor link. `nil` while the GVL is still loading —
    /// the count clause is then omitted rather than rendered as "0".
    let vendorCount: Int?
    let gvlNames: GvlNames
    let onAcceptAll: () -> Void
    let onRejectAll: () -> Void
    let onCustomize: () -> Void
    /// Direct tap-through from layer 1 to the vendor list (TCF v2.2 check #6).
    let onShowVendors: (() -> Void)?

    @Environment(\.colorScheme) private var scheme

    public init(
        config: BannerConfig,
        vendorCount: Int? = nil,
        gvlNames: GvlNames = GvlNames(),
        onAcceptAll: @escaping () -> Void,
        onRejectAll: @escaping () -> Void,
        onCustomize: @escaping () -> Void = {},
        onShowVendors: (() -> Void)? = nil
    ) {
        self.config = config
        self.vendorCount = vendorCount
        self.gvlNames = gvlNames
        self.onAcceptAll = onAcceptAll
        self.onRejectAll = onRejectAll
        self.onCustomize = onCustomize
        self.onShowVendors = onShowVendors
    }

    /// The layer-1 disclosure with the live vendor count filled in.
    private var message: String { Translations.render(config.message, vendorCount: vendorCount) }

    /// The Purposes / Special Features named exactly as the GVL names them, shown
    /// as a list under the notice. They are kept out of the translated copy because
    /// policy check #7 requires the *standardised* names — translating them
    /// ourselves is what failed the Roku review. `useStack`: purpose 1 + Stack 42,
    /// which covers purposes 2–11 exactly. See ``Layer1Disclosure``.
    private var purposeItems: Layer1Disclosure.Items { Layer1Disclosure.items(names: gvlNames, useStack: true) }
    private var vendorsLabel: String { Translations.render(config.vendorsText, vendorCount: vendorCount) }

    public var body: some View {
        // Read the safe-area inset BEFORE ignoring it, so the card background can
        // bleed to the screen edge while the buttons stay clear of the home
        // indicator (otherwise the last action sits under it and is hard to tap).
        GeometryReader { proxy in
          ZStack(alignment: .bottom) {
            Color.black.opacity(0.35)

            VStack(alignment: .leading, spacing: 12) {
                Text(config.title)
                    .font(.headline)
                    .foregroundStyle(textColor)
                // The layer-1 legal disclosure. It is long by design — TCF v2.2
                // requires storage/access, third-party processing, a data
                // example, the purposes, the scope, the withdrawal right and
                // the vendor count all on the first layer. Scrolls on small
                // screens rather than being truncated.
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(message)
                            .font(.subheadline)
                            .foregroundStyle(textColor.opacity(0.7))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Layer1PurposesBox(
                            items: purposeItems,
                            purposesLabel: config.purposesLabel,
                            specialFeaturesLabel: config.specialFeaturesLabel,
                            ink: textColor,
                            style: .phone
                        )
                    }
                }
                .frame(maxHeight: 360)

                // TCF v2.2 policy check #6 — a DIRECT link to the third-party
                // vendor list from layer 1, not only via Customize.
                if let onShowVendors {
                    Button(action: onShowVendors) {
                        Text(vendorsLabel)
                            .font(.subheadline.weight(.medium))
                            .underline()
                            .foregroundColor(textColor.opacity(0.9))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the list of third-party vendors")
                }

                // Reject + Accept side by side, the SAME size and shape (outlined
                // vs filled): equal prominence. Customize is the quieter text
                // button under them.
                HStack(spacing: 10) {
                    if config.showReject {
                        Button(action: onRejectAll) {
                            Text(config.rejectText)
                                .fontWeight(.medium)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .foregroundColor(textColor)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(textColor.opacity(0.22), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    Button(action: onAcceptAll) {
                        Text(config.acceptText)
                            .fontWeight(.medium)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundColor(config.primaryTextColor.swiftUIColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(RoundedRectangle(cornerRadius: 14).fill(config.primaryColor.swiftUIColor))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)

                Button(action: onCustomize) {
                    Text(config.settingsText)
                        .fontWeight(.medium)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                .foregroundColor(textColor.opacity(0.85))

                if config.showPoweredBy {
                    Text("Powered by Cookie Panda")
                        .font(.caption2)
                        .foregroundStyle(textColor.opacity(0.4))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, max(20, proxy.safeAreaInsets.bottom + 12))
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 22).fill(bgColor))
          }
          .ignoresSafeArea()
        }
    }

    private var textColor: Color {
        (scheme == .dark ? config.textDarkColor : config.textColor).swiftUIColor
    }
    private var bgColor: Color {
        (scheme == .dark ? config.backgroundDarkColor : config.backgroundColor).swiftUIColor
    }
}
