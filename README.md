# CookiePanda (iOS)

Native consent management for **iOS 15+**. Swift Package, SwiftUI, zero
third-party dependencies. Shares the verified consent core with the tvOS SDK.

- Spec-valid **TC string** + **Google AC string** encoded **on-device** (byte-for-byte
  parity with the web/Flutter/Android encoders, verified on the iPhone simulator).
- Writes the standard **`IABTCF_*` keys** to `UserDefaults.standard` (unprefixed)
  so Google Mobile Ads, etc. read consent.
- **IAB GPP v1.1** string (EU `tcfeuv2`, US `usnat` + state sections) built
  on-device, identical to the web SDK, written to the **`IABGPP_*` keys**.
- Monochrome Cookie Panda bottom-sheet banner; designer-restyleable.

## Install

Swift Package Manager — add the package and depend on `CookiePanda`.

## Use

```swift
import SwiftUI
import CookiePanda

@main
struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .cookiePanda(
                    token: "cp_your_app_token",
                    apiBaseUrl: URL(string: "https://edge.cookiepanda.app")!
                )
        }
    }
}
```

The banner overlays on first launch; an already-decided user sees nothing.

## What it does

1. Fetches config (`/v1/config/{token}?platform=ios`); monochrome default offline.
2. In a TCF jurisdiction, fetches the GVL + edge ATP list to disclose vendors + partners.
3. On Accept-all / Reject-all, builds the TC + AC string on-device, writes the
   `IABTCF_*` keys, and `POST`s consent (`app_token`, `tcf_string`, `gac_string`,
   `gpp_string`, `gpp_sid`, `source: mobile`).
4. Builds the GPP string for the visitor's jurisdiction and writes the IAB GPP
   in-app keys. EU → section 2 (mirrors the TC string); US → 7 (`usnat`) plus the
   state's section (e.g. California → `7_8`); elsewhere → no `IABGPP_*` keys.

| Key | Value |
|---|---|
| `IABGPP_HDR_Version` | `1` |
| `IABGPP_HDR_Sections` / `IABGPP_GppSID` | section ids, `_`-separated (e.g. `7_8`) |
| `IABGPP_HDR_GppString` | the full GPP string |
| `IABGPP_<id>_String` | each section's payload (e.g. `IABGPP_2_String`) |

Every `IABGPP_*` key is removed when no section applies and on
`CookiePandaStorage.reset()`.

When a vendor's details page opens (layer 2 → Vendors → a vendor), the SDK loads
that vendor's device storage list from `{apiBaseUrl}/v1/vendor-storage/{id}.js`,
falling back to the vendor's own `deviceStorageDisclosureUrl` (https only).

## API

`.cookiePanda(token:apiBaseUrl:locale:rememberDecision:resurfaceControl:onChange:)`, and the same with a
trailing `banner:` closure for your own layer 1 (see "Your own banner" below).

### Ad-request params

Same fields as the web SDK's `CookiePanda.getAdParams()`:

```swift
let p = CookiePandaSDK.getAdParams()
// p.gdpr (0/1), p.gdprConsent (TC string), p.addtlConsent (AC string),
// p.gpp (GPP string), p.gppSid ([Int], e.g. [7, 8])
adURL += "&gdpr=\(p.gdpr)&gdpr_consent=\(p.gdprConsent)&gpp=\(p.gpp)"
       + "&gpp_sid=\(p.gppSid.map(String.init).joined(separator: ","))"
```

## Resurfacing the CMP (TCF v2.2 policy checks #31 / #32)

Users must be able to withdraw consent as easily as they gave it. Once a
decision exists the SDK floats a monochrome **"Privacy choices"** control that
re-opens layer 1. Turn it off with `resurfaceControl: false` and drive it from
your own settings screen instead:

```swift
Button("Privacy choices") { CookiePandaPreferences.open() }
```

`CookiePandaPreferences.open()` re-opens the consent UI on every mounted
container. It does **not** wipe the stored decision — the previous choice stays
in force until the user commits a new one. The banner's own layer-1
"See our N vendors" link (policy check #6) opens layer 2 straight on the vendor
list; the count comes from the live GVL, never a hardcoded figure.

## Your own banner (Enterprise)

On the Enterprise plan (feature `custom_banner`) you can draw **layer 1** of the
consent UI yourself. Cookie Panda keeps everything else: the config, the locked
TCF notice, the purposes, the vendor count, translations, the decision (TC
string, GPP, `IABTCF_*` keys, consent record, `onChange`), layer 2 (Customize /
vendor list) and the Privacy choices control.

```swift
ContentView()
    .cookiePanda(token: "cp_your_app_token",
                 apiBaseUrl: URL(string: "https://edge.cookiepanda.app")!) { content, actions in
        VStack(alignment: .leading, spacing: 12) {
            Text(content.title).font(.headline)
            ScrollView { Text(content.message) }          // in full
            ForEach(content.purposes, id: \.self) { Text("• \($0)") }
            if let vendors = content.vendorsText {
                Button(vendors, action: actions.showVendors)
            }
            HStack {                                       // same size, same screen
                Button(content.rejectText, action: actions.rejectAll)
                Button(content.acceptText, action: actions.acceptAll)
            }
            Button(content.customizeText, action: actions.customize)
        }
    }
```

The closure is a `@ViewBuilder`; `CookiePandaModifier(..., banner:)` takes the
same thing as a `CustomBannerRenderer` (`(CustomBannerContent, CustomBannerActions) -> AnyView`).

Your banner is used only when the loaded config says `custom_ui_allowed: true`
(the plan includes `custom_banner` and the dashboard switch is on). If the config
can't be loaded, or the flag is false, the standard banner shows and the SDK logs
one warning (`os.Logger`, subsystem `app.cookiepanda`, category `custom-banner`).
SwiftUI gives no way to catch an error thrown while your view is drawn, so the
SDK can't fall back if your view breaks: test it.

`CustomBannerContent`

| Field | Type | Meaning |
|---|---|---|
| `title` | `String` | Localized title |
| `message` | `String` | The layer-1 notice. Under the TCF it is the locked, certified text with the vendor count filled in. Show it in full. |
| `tcf` | `Bool` | The IAB TCF applies (EU / EEA / UK / CH) |
| `purposesLabel` | `String` | "Purposes" |
| `purposes` | `[String]` | TCF only: the purpose / Stack names exactly as the standard banner lists them. Empty otherwise. |
| `specialFeaturesLabel` | `String` | "Special features" |
| `specialFeatures` | `[String]` | TCF only: the special feature names. Empty otherwise. |
| `vendorCount` | `Int?` | Disclosed vendors; nil outside the TCF or while unknown |
| `vendorsText` | `String?` | "See our 12 partners"; nil when there is no vendor list |
| `acceptText`, `rejectText`, `customizeText` | `String` | Button labels |
| `showReject` | `Bool` | Always true under the TCF |
| `canCustomize` | `Bool` | `customize()` opens layer 2 (always true on iOS) |
| `reopened` | `Bool` | Shown again from Privacy choices (a decision exists) |
| `colors` | `CustomBannerColors` | `primary`, `primaryText`, `background`, `text` (`ColorRGB`, `.swiftUIColor`), resolved for light / dark mode |
| `locale` | `String` | Language of the copy ("en", "de", …) |

`CustomBannerActions`

| Action | What it does |
|---|---|
| `acceptAll()` | Same as the standard Accept all |
| `rejectAll()` | Same as the standard Reject all |
| `customize()` | Hides your layer 1 and opens the SDK's layer 2; closing layer 2 shows your layer 1 again |
| `showVendors()` | Opens layer 2 on the vendor list (does nothing when `vendorsText` is nil) |
| `close()` | First show: Reject all. Reopened from Privacy choices: closes and keeps the stored decision |

Every decision goes through the same code as the standard buttons. The consent
record's user agent ends in `(custom-ui)` when your layer 1 was on screen, so
audits can tell.

**Your responsibility.** The SDK can't check what you draw, so you, the
publisher, are responsible for it:
- show `message` in full (scrolling is fine, cutting it is not);
- under the TCF, show `purposes` (and `specialFeatures`) and the vendor link (`vendorsText` → `showVendors()`);
- Accept all and Reject all equally prominent (same size and weight) on the same screen;
- Customize reachable from layer 1;
- nothing pre-selected.

No "Powered by Cookie Panda" is needed on your banner.

The Example app shows one: launch it with `custom -edge <edge URL> -token <token>`
(`SampleConsentBanner` in `Example/Sources/ExampleApp.swift`).

## Status

Encoder parity-validated on the iPhone simulator (`xcodebuild test`); package
builds for iOS. Granular per-purpose "Customize" screen is a follow-up; the first
surface is Accept-all / Reject-all (consent-only, full Reject parity). ATT prompt
is the app's responsibility — the SDK owns consent only.
