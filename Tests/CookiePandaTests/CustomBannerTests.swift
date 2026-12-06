import XCTest
@testable import CookiePanda

/// Your own banner (Enterprise): the `custom_ui_allowed` flag, the content a
/// custom layer 1 gets, close() and the fallback to the standard banner.
final class CustomBannerTests: XCTestCase {
    private func decode(_ json: [String: Any]) throws -> RemoteConfig {
        try CookiePandaAPI(baseUrl: URL(string: "https://edge.example.com")!)
            .decodeConfig(from: JSONSerialization.data(withJSONObject: json))
    }

    // MARK: custom_ui_allowed

    func testAllowedFlagParsing() throws {
        XCTAssertTrue(try decode(["banner": [:], "custom_ui_allowed": true]).customUIAllowed)
        XCTAssertFalse(try decode(["banner": [:], "custom_ui_allowed": false]).customUIAllowed)
        XCTAssertFalse(try decode(["banner": [:]]).customUIAllowed, "missing → false")
        XCTAssertFalse(try decode(["banner": [:], "custom_ui_allowed": "yes"]).customUIAllowed)
        XCTAssertFalse(try decode(["banner": [:], "custom_ui_allowed": NSNull()]).customUIAllowed)
        // Only the top-level key counts.
        XCTAssertFalse(try decode(["banner": ["behavior": ["custom_ui": true]]]).customUIAllowed)
    }

    // MARK: content

    func testTcfContentIsTheStandardBannerText() {
        var c = BannerConfig()
        c.message = Translations.forLocale("en")["message"]!
        let content = CustomBannerContent.make(
            config: c, tcf: true, vendorCount: 12, gvlNames: GvlNames(),
            hasVendorList: true, reopened: false, locale: "en", dark: false)

        // The locked notice with the count filled in — what CookiePandaBannerView shows.
        XCTAssertEqual(content.message, Translations.render(c.message, vendorCount: 12))
        XCTAssertTrue(content.message.contains("12 partners"), content.message)
        XCTAssertFalse(content.message.contains("{vendors}"))
        XCTAssertFalse(content.message.contains("[["))
        // Purposes: purpose 1 + Stack 42, as the purposes box lists them.
        let items = Layer1Disclosure.items(names: GvlNames(), useStack: true)
        XCTAssertFalse(content.purposes.isEmpty)
        XCTAssertEqual(content.purposes, items.purposes)
        XCTAssertEqual(content.specialFeatures, items.specialFeatures)
        XCTAssertEqual(content.purposesLabel, "Purposes")
        XCTAssertEqual(content.specialFeaturesLabel, "Special features")
        XCTAssertEqual(content.vendorCount, 12)
        XCTAssertEqual(content.vendorsText, "See our 12 partners")
        XCTAssertTrue(content.tcf)
        XCTAssertTrue(content.showReject)
        XCTAssertTrue(content.canCustomize)
        XCTAssertFalse(content.reopened)
        XCTAssertEqual(content.acceptText, "Accept all")
        XCTAssertEqual(content.rejectText, "Reject all")
        XCTAssertEqual(content.customizeText, "Customize")
        XCTAssertEqual(content.locale, "en")
    }

    func testTcfShowsRejectEvenIfTheConfigHidesIt() {
        var c = BannerConfig()
        c.showReject = false
        let content = CustomBannerContent.make(
            config: c, tcf: true, vendorCount: 3, gvlNames: GvlNames(),
            hasVendorList: true, reopened: false, locale: "en", dark: false)
        XCTAssertTrue(content.showReject)
    }

    func testUnknownCountDropsTheCountClause() {
        let c = BannerConfig()
        let content = CustomBannerContent.make(
            config: c, tcf: true, vendorCount: nil, gvlNames: GvlNames(),
            hasVendorList: false, reopened: false, locale: "en", dark: false)
        XCTAssertNil(content.vendorCount)
        XCTAssertNil(content.vendorsText)
        XCTAssertEqual(content.message, Translations.render(c.message, vendorCount: nil))
        XCTAssertFalse(content.message.contains("{vendors}"))
    }

    func testNonTcfContentIsTheCustomerMessageWithoutPurposes() {
        var c = BannerConfig()
        c.message = "We use cookies to make this app work."
        c.showReject = false
        let content = CustomBannerContent.make(
            config: c, tcf: false, vendorCount: nil, gvlNames: GvlNames(),
            hasVendorList: false, reopened: true, locale: "de", dark: false)
        XCTAssertEqual(content.message, "We use cookies to make this app work.")
        XCTAssertTrue(content.purposes.isEmpty)
        XCTAssertTrue(content.specialFeatures.isEmpty)
        XCTAssertNil(content.vendorCount)
        XCTAssertNil(content.vendorsText)
        XCTAssertFalse(content.tcf)
        XCTAssertFalse(content.showReject, "outside the TCF the dashboard decides")
        XCTAssertTrue(content.reopened)
        XCTAssertEqual(content.locale, "de")
    }

    func testColorsFollowTheAppearance() {
        let c = BannerConfig()
        let light = CustomBannerContent.make(config: c, tcf: false, vendorCount: nil, gvlNames: GvlNames(),
                                             hasVendorList: false, reopened: false, locale: "en", dark: false)
        let dark = CustomBannerContent.make(config: c, tcf: false, vendorCount: nil, gvlNames: GvlNames(),
                                            hasVendorList: false, reopened: false, locale: "en", dark: true)
        XCTAssertEqual(light.colors.background, c.backgroundColor)
        XCTAssertEqual(light.colors.text, c.textColor)
        XCTAssertEqual(dark.colors.background, c.backgroundDarkColor)
        XCTAssertEqual(dark.colors.text, c.textDarkColor)
        XCTAssertEqual(dark.colors.primary, c.primaryColor)
        XCTAssertEqual(dark.colors.primaryText, c.primaryTextColor)
    }

    // MARK: close(), fallback, record

    func testCloseRejectsOnFirstShowAndKeepsTheDecisionWhenReopened() {
        XCTAssertEqual(CustomBannerRules.closeOutcome(reopened: false), .rejectAll)
        XCTAssertEqual(CustomBannerRules.closeOutcome(reopened: true), .keepDecision)
    }

    func testFallsBackToTheStandardBannerWhenNotAllowed() {
        XCTAssertEqual(CustomBannerRules.mode(hasRenderer: false, customUIAllowed: true), .standard)
        XCTAssertEqual(CustomBannerRules.mode(hasRenderer: false, customUIAllowed: nil), .standard)
        XCTAssertEqual(CustomBannerRules.mode(hasRenderer: true, customUIAllowed: true), .custom)
        XCTAssertEqual(CustomBannerRules.mode(hasRenderer: true, customUIAllowed: false), .standardNotAllowed)
        // Config not loaded.
        XCTAssertEqual(CustomBannerRules.mode(hasRenderer: true, customUIAllowed: nil), .standardNotAllowed)
    }

    func testRecordUserAgentMarksTheCustomLayer() {
        XCTAssertEqual(CustomBannerRules.userAgent("CookiePanda-iOS/0.2", customUI: false), "CookiePanda-iOS/0.2")
        XCTAssertEqual(CustomBannerRules.userAgent("CookiePanda-iOS/0.2", customUI: true), "CookiePanda-iOS/0.2 (custom-ui)")
    }
}
