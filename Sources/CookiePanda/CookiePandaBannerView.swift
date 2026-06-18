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

                Button(action: onAcceptAll) {
                    Text(config.acceptText)
                        .fontWeight(.medium)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(config.primaryColor.swiftUIColor)
                .controlSize(.large)
                .padding(.top, 4)

                if config.showReject {
                    Button(action: onRejectAll) {
                        Text(config.rejectText)
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .tint(textColor)
                }

                Button(action: onCustomize) {
                    Text(config.settingsText)
                        .fontWeight(.medium)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .foregroundColor(textColor.opacity(0.85))

                Text("Powered by Cookie Panda")
                    .font(.caption2)
                    .foregroundStyle(textColor.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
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
