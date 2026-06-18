import SwiftUI

/// iOS consent banner — a monochrome bottom sheet (the Cookie Panda mobile
/// design): title + message, filled Accept, outlined Reject, powered-by.
public struct CookiePandaBannerView: View {
    let config: BannerConfig
    let onAcceptAll: () -> Void
    let onRejectAll: () -> Void
    let onCustomize: () -> Void

    @Environment(\.colorScheme) private var scheme

    public init(
        config: BannerConfig,
        onAcceptAll: @escaping () -> Void,
        onRejectAll: @escaping () -> Void,
        onCustomize: @escaping () -> Void = {}
    ) {
        self.config = config
        self.onAcceptAll = onAcceptAll
        self.onRejectAll = onRejectAll
        self.onCustomize = onCustomize
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.35).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12) {
                Text(config.title)
                    .font(.headline)
                    .foregroundStyle(textColor)
                Text(config.message)
                    .font(.subheadline)
                    .foregroundStyle(textColor.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)

                // Accept + Reject share the SAME rounded-rect shape (filled vs outlined).
                Button(action: onAcceptAll) {
                    Text(config.acceptText)
                        .fontWeight(.medium)
                        .foregroundColor(config.primaryTextColor.swiftUIColor)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(RoundedRectangle(cornerRadius: 14).fill(config.primaryColor.swiftUIColor))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)

                if config.showReject {
                    Button(action: onRejectAll) {
                        Text(config.rejectText)
                            .fontWeight(.medium)
                            .foregroundColor(textColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(textColor.opacity(0.22), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                }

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
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 22)
                    .fill(bgColor)
                    .ignoresSafeArea(edges: .bottom)
            )
        }
    }

    private var textColor: Color {
        (scheme == .dark ? config.textDarkColor : config.textColor).swiftUIColor
    }
    private var bgColor: Color {
        (scheme == .dark ? config.backgroundDarkColor : config.backgroundColor).swiftUIColor
    }
}
