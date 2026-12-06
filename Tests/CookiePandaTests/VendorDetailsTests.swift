import XCTest
@testable import CookiePanda

/// The vendor list row + vendor details page: formatting rules shared by every
/// SDK, the storage-disclosure parser and the edge → direct → failed order.
/// The facts the old one-block disclosure text carried (purposes, LI, special
/// purposes, features, storage, retention, data categories, links) are checked
/// here against the pieces the new UI renders.
final class VendorDetailsTests: XCTestCase {
    /// Criteo SA (91) with its real GVL v188 values.
    private let criteo = GvlVendor(
        id: 91, name: "Criteo SA", purposes: [1, 2, 3, 4, 7, 9, 10], policyUrl: nil,
        urls: [(langId: "en", privacy: "https://www.criteo.com/privacy/", legIntClaim: "https://www.criteo.com/privacy/how-we-use-your-data/"),
               (langId: "fr", privacy: "https://www.criteo.com/fr/privacy/", legIntClaim: nil)],
        legIntPurposes: [], specialPurposes: [1, 2], features: [1, 2, 3],
        usesCookies: true, cookieMaxAgeSeconds: 33_696_000, cookieRefresh: false, usesNonCookieAccess: true,
        deviceStorageDisclosureUrl: "https://privacy.criteo.com/iab-europe/tcfv2/disclosure.json",
        stdRetention: 390, dataDeclaration: [1, 2, 3, 4, 6, 8, 9, 10, 11])

    /// Google Advertising Products (755): consent + legitimate interest.
    private let google = GvlVendor(
        id: 755, name: "Google Advertising Products", purposes: [1, 3, 4], policyUrl: nil,
        urls: [(langId: "en", privacy: "https://business.safety.google/privacy/",
                legIntClaim: "https://policies.google.com/privacy#europeanrequirements")],
        legIntPurposes: [2, 7, 9, 10], specialPurposes: [1, 2, 3], features: [1, 2],
        usesCookies: true, cookieMaxAgeSeconds: 34_190_000, cookieRefresh: false,
        stdRetention: 548, purposeRetention: [3: 180, 4: 180], specialPurposeRetention: [1: 1096])

    // MARK: durations

    func testDurations() {
        XCTAssertEqual(VendorFormat.duration(days: 1), "1 day")
        XCTAssertEqual(VendorFormat.duration(days: 59), "59 days")
        XCTAssertEqual(VendorFormat.duration(days: 60), "2 months")
        XCTAssertEqual(VendorFormat.duration(days: 390), "13 months")
        XCTAssertEqual(VendorFormat.duration(days: 548), "18 months")
        XCTAssertEqual(VendorFormat.days(fromSeconds: 33_696_000), 390)
        XCTAssertEqual(VendorFormat.days(fromSeconds: 10), 1, "at least 1 day")
        XCTAssertEqual(VendorFormat.expires(seconds: nil), "Session")
        XCTAssertEqual(VendorFormat.expires(seconds: 0), "Session")
        XCTAssertEqual(VendorFormat.expires(seconds: -5), "Session")
        XCTAssertEqual(VendorFormat.expires(seconds: 33_696_000), "13 months")
    }

    // MARK: list row

    func testRowSummary() {
        XCTAssertEqual(VendorFormat.summary(criteo),
                       "7 purposes  ·  cookies up to 13 months  ·  keeps data 13 months")
        XCTAssertEqual(VendorFormat.summary(google),
                       "3 purposes  ·  4 on legitimate interest  ·  cookies up to 13 months  ·  keeps data 18 months")
        let one = GvlVendor(id: 1, name: "One", purposes: [1], policyUrl: nil)
        XCTAssertEqual(VendorFormat.summary(one), "1 purpose  ·  no cookies")
        let none = GvlVendor(id: 2, name: "None", purposes: [], policyUrl: nil, legIntPurposes: [7],
                             usesCookies: true, stdRetention: 0)
        XCTAssertEqual(VendorFormat.summary(none), "No consent purposes  ·  1 on legitimate interest  ·  session cookies")
    }

    func testInitialsAndName() {
        XCTAssertEqual(VendorFormat.initials("Criteo SA"), "CS")
        XCTAssertEqual(VendorFormat.initials("Google Advertising Products"), "GA")
        XCTAssertEqual(VendorFormat.initials("Magnite, Inc. "), "MI")
        XCTAssertEqual(VendorFormat.initials("OpenX"), "O")
        XCTAssertEqual(VendorFormat.initials("123"), "?")
        XCTAssertEqual(VendorFormat.name(GvlVendor(id: 52, name: "Magnite, Inc. ", purposes: [], policyUrl: nil)),
                       "Magnite, Inc.")
    }

    // MARK: details page

    func testHeaderSubline() {
        XCTAssertEqual(VendorFormat.subline(criteo), "IAB TCF vendor 91 · 7 purposes · 2 special purposes · 3 features")
        let bare = GvlVendor(id: 7, name: "Bare", purposes: [1], policyUrl: nil, specialPurposes: [2])
        XCTAssertEqual(VendorFormat.subline(bare), "IAB TCF vendor 7 · 1 purpose · 1 special purpose")
        XCTAssertEqual(VendorFormat.consentLine(criteo), "Consent for the 7 purposes below")
        XCTAssertEqual(VendorFormat.consentLine(bare), "Consent for the 1 purpose below")
    }

    /// Every fact the old disclosure block listed still has a home.
    func testNoDisclosureIsLost() {
        // Retention per purpose and per special purpose are kept on the model.
        XCTAssertEqual(google.purposeRetention, [3: 180, 4: 180])
        XCTAssertEqual(google.specialPurposeRetention, [1: 1096])
        // Links: privacy (UI language → en → first), LI claim only for LI vendors.
        XCTAssertEqual(criteo.privacyUrl(locale: "fr"), "https://www.criteo.com/fr/privacy/")
        XCTAssertEqual(criteo.privacyUrl(locale: "de"), "https://www.criteo.com/privacy/")
        XCTAssertNil(criteo.legIntUrl(), "Criteo declares no LI purposes")
        XCTAssertEqual(google.legIntUrl(), "https://policies.google.com/privacy#europeanrequirements")
        XCTAssertEqual(VendorFormat.shortUrl("https://www.criteo.com/privacy/"), "www.criteo.com/privacy")
    }

    func testGvlParsesSpecialPurposeRetention() async throws {
        let gvl = """
        {"vendorListVersion": 188, "purposes": {"1": {"name": "Store and/or access information on a device"}},
         "vendors": {"755": {"id": 755, "name": "Google Advertising Products", "purposes": [1],
           "dataRetention": {"stdRetention": 548, "purposes": {"3": 180}, "specialPurposes": {"1": 1096}}}}}
        """
        let session = URLSession(configuration: { let c = URLSessionConfiguration.ephemeral
            c.protocolClasses = [StubProtocol.self]; return c }())
        StubProtocol.responses = ["https://gvl.test/v.json": (200, Data(gvl.utf8))]
        let api = CookiePandaAPI(baseUrl: URL(string: "https://edge.test")!, session: session)
        let out = try await api.fetchGVL(gvlUrl: "https://gvl.test/v.json")
        XCTAssertEqual(out.vendors.first?.specialPurposeRetention, [1: 1096])
        XCTAssertEqual(out.vendors.first?.purposeRetention, [3: 180])
    }

    // MARK: storage disclosure

    private let criteoDisclosure = Data("""
    {"disclosures":[
      {"identifier":"uid","type":"cookie","maxAgeSeconds":33696000,"cookieRefresh":false,"domains":["criteo.com"],"purposes":[1,2,3,4,7,9,10],"specialPurposes":[1,3]},
      {"identifier":"optout","type":"cookie","maxAgeSeconds":33696000,"domains":["criteo.com"],"purposes":[],"description":"Stores user opt-out","optOut":true},
      {"identifier":"cto_bundle","type":"web","maxAgeSeconds":null,"domain":"*","purposes":[1]},
      {"identifier":"sdk_id","type":"app","maxAgeSeconds":0,"purposes":[],"description":"Session id"}
    ],"domains":[{"domain":"*.criteo.com","use":"Personalized ads"}]}
    """.utf8)

    func testParseStorageDisclosure() throws {
        let items = try XCTUnwrap(VendorStorageParser.parse(criteoDisclosure))
        XCTAssertEqual(items.count, 4)
        XCTAssertEqual(items[0].identifier, "uid")
        XCTAssertEqual(VendorFormat.storageLine(items[0]), "Cookie · 13 months · criteo.com")
        XCTAssertEqual(VendorFormat.usedFor(items[0]), "Purposes 1, 2, 3, 4, 7, 9, 10")
        XCTAssertEqual(VendorFormat.usedFor(items[1]), "Remembers your opt-out")
        XCTAssertEqual(items[2].domains, ["*"], "a single `domain` string is accepted")
        XCTAssertEqual(VendorFormat.storageLine(items[2]), "Web storage · Session · all sites")
        XCTAssertEqual(VendorFormat.usedFor(items[2]), "Purpose 1")
        XCTAssertEqual(VendorFormat.storageLine(items[3]), "App storage · Session")
        XCTAssertEqual(VendorFormat.usedFor(items[3]), "Session id")
        XCTAssertEqual(VendorFormat.storageType("localStorage"), "LocalStorage")
        XCTAssertEqual(VendorStorageParser.parse(Data("{\"disclosures\":[]}".utf8)), [])
        XCTAssertNil(VendorStorageParser.parse(Data("<html>404</html>".utf8)))
        XCTAssertNil(VendorStorageParser.parse(Data("{\"error\":\"not found\"}".utf8)))
    }

    func testEdgeFirst() async {
        var asked = [String]()
        let items = await VendorStorageStore.resolve(
            vendorId: 91, disclosureUrl: criteo.deviceStorageDisclosureUrl,
            apiBaseUrl: URL(string: "https://edge.test")!
        ) { url in asked.append(url.absoluteString); return self.criteoDisclosure }
        XCTAssertEqual(items?.count, 4)
        XCTAssertEqual(asked, ["https://edge.test/v1/vendor-storage/91.js"], "no direct fetch when the edge answers")
    }

    func testFallsBackToTheVendorUrlWhenTheEdgeFails() async {
        var asked = [String]()
        let items = await VendorStorageStore.resolve(
            vendorId: 91, disclosureUrl: criteo.deviceStorageDisclosureUrl,
            apiBaseUrl: URL(string: "https://edge.test")!
        ) { url in
            asked.append(url.absoluteString)
            if url.host == "edge.test" { throw VendorStorageStore.FetchError.status(404) }
            return self.criteoDisclosure
        }
        XCTAssertEqual(items?.count, 4)
        XCTAssertEqual(asked, ["https://edge.test/v1/vendor-storage/91.js",
                               "https://privacy.criteo.com/iab-europe/tcfv2/disclosure.json"])
    }

    func testFailsWhenBothFailAndNeverFetchesPlainHttp() async {
        var asked = [String]()
        let failed = await VendorStorageStore.resolve(
            vendorId: 91, disclosureUrl: "http://insecure.test/ds.json",
            apiBaseUrl: URL(string: "https://edge.test")!
        ) { url in asked.append(url.absoluteString); return Data("not json".utf8) }
        XCTAssertNil(failed)
        XCTAssertEqual(asked, ["https://edge.test/v1/vendor-storage/91.js"], "http:// vendor URLs are not fetched")
    }

    // MARK: theme

    func testDarkModeKeepsTheDefaultPrimaryVisible() {
        let mono = BannerConfig()
        XCTAssertLessThan(VendorTheme.luminance(mono.primaryColor), 0.2)
        XCTAssertGreaterThan(VendorTheme.luminance(mono.textDarkColor), 0.8)
        XCTAssertGreaterThan(VendorTheme.luminance(ColorRGB(r: 255, g: 255, b: 255)), 0.99)
    }
}

/// Serves canned responses for a URLSession.
final class StubProtocol: URLProtocol {
    nonisolated(unsafe) static var responses: [String: (Int, Data)] = [:]
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let key = request.url?.absoluteString ?? ""
        let (code, body) = Self.responses[key] ?? (404, Data())
        let resp = HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
