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

## API

`.cookiePanda(token:apiBaseUrl:locale:rememberDecision:resurfaceControl:onChange:)`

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

## Status

Encoder parity-validated on the iPhone simulator (`xcodebuild test`); package
builds for iOS. Granular per-purpose "Customize" screen is a follow-up; the first
surface is Accept-all / Reject-all (consent-only, full Reject parity). ATT prompt
is the app's responsibility — the SDK owns consent only.
