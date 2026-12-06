import Foundation
import SwiftUI
import os

// Your own banner (Enterprise, feature `custom_banner`).
//
// The app draws layer 1 itself; the SDK hands it the text it must show and the
// actions, and keeps everything else: the config, the locked TCF notice, the
// purposes list, the vendor count, translations, the decision (TC string, GPP,
// storage, consent record, onChange), layer 2 and the Privacy choices control.
//
// Used only when the app passes a `banner:` renderer to `.cookiePanda(...)`
// AND `/v1/config` says `custom_ui_allowed: true` (the tenant has
// custom_banner and has not switched it off in the dashboard). Otherwise the
// standard banner shows and one warning is logged.

/// The dashboard colors, resolved for the current light/dark appearance.
public struct CustomBannerColors: Equatable, Sendable {
    public let primary: ColorRGB
    public let primaryText: ColorRGB
    public let background: ColorRGB
    public let text: ColorRGB

    public init(primary: ColorRGB, primaryText: ColorRGB, background: ColorRGB, text: ColorRGB) {
        self.primary = primary
        self.primaryText = primaryText
        self.background = background
        self.text = text
    }
}

/// Everything a custom layer 1 must show — exactly the text the standard
/// banner shows.
public struct CustomBannerContent: Equatable, Sendable {
    /// Localized title.
    public let title: String
    /// The layer-1 notice. Under the IAB TCF it is the locked, certified
    /// disclosure with the vendor count already filled in. Show it in full.
    public let message: String
    /// The IAB TCF applies (EU / EEA / UK / CH).
    public let tcf: Bool
    /// e.g. "Purposes".
    public let purposesLabel: String
    /// TCF only: the layer-1 purpose / Stack names (GVL names), exactly as the
    /// standard banner lists them. Empty outside the TCF.
    public let purposes: [String]
    /// e.g. "Special features".
    public let specialFeaturesLabel: String
    /// TCF only: the special feature names. Empty outside the TCF.
    public let specialFeatures: [String]
    /// Disclosed vendors; nil outside the TCF or while the count is unknown.
    public let vendorCount: Int?
    /// "See our 12 partners"; nil when there is no vendor list to open.
    public let vendorsText: String?
    public let acceptText: String
    public let rejectText: String
    public let customizeText: String
    /// Always true under the TCF.
    public let showReject: Bool
    /// Whether `customize()` opens the SDK's layer 2. Always true on iOS: the
    /// standard banner's Customize opens layer 2 in every region.
    public let canCustomize: Bool
    /// Shown again from Privacy choices: a decision already exists.
    public let reopened: Bool
    /// The dashboard colors for the current light/dark appearance.
    public let colors: CustomBannerColors
    /// Language code used for the copy ("en", "de", …).
    public let locale: String

    public init(
        title: String,
        message: String,
        tcf: Bool,
        purposesLabel: String = "Purposes",
        purposes: [String] = [],
        specialFeaturesLabel: String = "Special features",
        specialFeatures: [String] = [],
        vendorCount: Int? = nil,
        vendorsText: String? = nil,
        acceptText: String = "Accept all",
        rejectText: String = "Reject all",
        customizeText: String = "Customize",
        showReject: Bool = true,
        canCustomize: Bool = true,
        reopened: Bool = false,
        colors: CustomBannerColors = CustomBannerContent.defaultColors,
        locale: String = "en"
    ) {
        self.title = title
        self.message = message
        self.tcf = tcf
        self.purposesLabel = purposesLabel
        self.purposes = purposes
        self.specialFeaturesLabel = specialFeaturesLabel
        self.specialFeatures = specialFeatures
        self.vendorCount = vendorCount
        self.vendorsText = vendorsText
        self.acceptText = acceptText
        self.rejectText = rejectText
        self.customizeText = customizeText
        self.showReject = showReject
        self.canCustomize = canCustomize
        self.reopened = reopened
        self.colors = colors
        self.locale = locale
    }

    /// The Cookie Panda monochrome light theme (for previews).
    public static let defaultColors: CustomBannerColors = {
        let c = BannerConfig()
        return CustomBannerColors(primary: c.primaryColor, primaryText: c.primaryTextColor,
                                  background: c.backgroundColor, text: c.textColor)
    }()

    /// Builds the content from the same values the standard banner uses
    /// (``CookiePandaBannerView``): the rendered notice, the GVL purpose names
    /// (purpose 1 + Stack 42) and the vendor link. Pure, so it is unit-tested.
    ///
    /// - Parameters:
    ///   - config: the localized banner config (customer copy already applied;
    ///     under the TCF the message is the locked disclosure).
    ///   - hasVendorList: the disclosed vendor list is loaded, so `showVendors()`
    ///     can open it.
    ///   - dark: resolve the colors for dark mode.
    static func make(
        config: BannerConfig,
        tcf: Bool,
        vendorCount: Int?,
        gvlNames: GvlNames,
        hasVendorList: Bool,
        reopened: Bool,
        locale: String,
        dark: Bool
    ) -> CustomBannerContent {
        let count = tcf && (vendorCount ?? 0) > 0 ? vendorCount : nil
        let items = tcf ? Layer1Disclosure.items(names: gvlNames, useStack: true)
                        : Layer1Disclosure.Items(purposes: [], specialFeatures: [])
        return CustomBannerContent(
            title: config.title,
            message: Translations.render(config.message, vendorCount: count),
            tcf: tcf,
            purposesLabel: config.purposesLabel,
            purposes: items.purposes,
            specialFeaturesLabel: config.specialFeaturesLabel,
            specialFeatures: items.specialFeatures,
            vendorCount: count,
            vendorsText: hasVendorList ? Translations.render(config.vendorsText, vendorCount: count) : nil,
            acceptText: config.acceptText,
            rejectText: config.rejectText,
            customizeText: config.settingsText,
            showReject: tcf ? true : config.showReject,
            canCustomize: true,
            reopened: reopened,
            colors: CustomBannerColors(
                primary: config.primaryColor,
                primaryText: config.primaryTextColor,
                background: dark ? config.backgroundDarkColor : config.backgroundColor,
                text: dark ? config.textDarkColor : config.textColor
            ),
            locale: locale
        )
    }
}

/// What a custom layer 1 calls. Every decision goes through the same commit as
/// the standard buttons (TC string, GPP, storage, consent record, onChange).
public struct CustomBannerActions {
    /// Accept all — same as the standard Accept all button.
    public let acceptAll: () -> Void
    /// Reject all — same as the standard Reject all button.
    public let rejectAll: () -> Void
    /// Hide the custom layer 1 and open the SDK's layer 2. Back from layer 2
    /// shows the custom layer 1 again.
    public let customize: () -> Void
    /// Open layer 2 on the vendor list. Does nothing when `vendorsText` is nil.
    public let showVendors: () -> Void
    /// The close / Back behavior: on first show it is Reject all; when reopened
    /// from Privacy choices it closes and keeps the stored decision.
    public let close: () -> Void

    public init(
        acceptAll: @escaping () -> Void,
        rejectAll: @escaping () -> Void,
        customize: @escaping () -> Void,
        showVendors: @escaping () -> Void,
        close: @escaping () -> Void
    ) {
        self.acceptAll = acceptAll
        self.rejectAll = rejectAll
        self.customize = customize
        self.showVendors = showVendors
        self.close = close
    }
}

/// The renderer the app registers: draws layer 1 from the content and calls
/// the actions. See `.cookiePanda(..., banner:)`.
public typealias CustomBannerRenderer = (CustomBannerContent, CustomBannerActions) -> AnyView

/// The rules around the custom layer 1, kept pure for the unit tests.
enum CustomBannerRules {
    static let log = Logger(subsystem: "app.cookiepanda", category: "custom-banner")
    static let notAllowedWarning =
        "custom banner needs the Enterprise plan (custom_banner) and the dashboard switch on; showing the standard banner"

    enum Mode: Equatable {
        /// No renderer registered.
        case standard
        /// Renderer registered and allowed by the config.
        case custom
        /// Renderer registered but the config was not loaded, or says no:
        /// show the standard banner and log one warning.
        case standardNotAllowed
    }

    static func mode(hasRenderer: Bool, customUIAllowed: Bool?) -> Mode {
        guard hasRenderer else { return .standard }
        return customUIAllowed == true ? .custom : .standardNotAllowed
    }

    enum CloseOutcome: Equatable {
        /// First show: Back means Reject all.
        case rejectAll
        /// Reopened from Privacy choices: hide and keep the stored decision.
        case keepDecision
    }

    static func closeOutcome(reopened: Bool) -> CloseOutcome {
        reopened ? .keepDecision : .rejectAll
    }

    /// The consent record's user agent; a decision taken while the custom
    /// layer 1 was in use says so, for audits.
    static func userAgent(_ base: String, customUI: Bool) -> String {
        customUI ? "\(base) (custom-ui)" : base
    }
}
