# CookiePanda (iOS)

Native consent management for **iOS 15+**. Swift Package, SwiftUI, zero
third-party dependencies. Shares the verified consent core with the tvOS SDK.

- Spec-valid **TC string** + **Google AC string** encoded **on-device** (byte-for-byte
  parity with the web/Flutter/Android encoders, verified on the iPhone simulator).
- Writes the standard **`IABTCF_*` keys** to `UserDefaults.standard` (unprefixed)
  so Google Mobile Ads, etc. read consent.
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
   `IABTCF_*` keys, and `POST`s consent (`app_token`, `tcf_string`, `gac_string`, `source: mobile`).

## API

`.cookiePanda(token:apiBaseUrl:locale:rememberDecision:resurfaceControl:onChange:)`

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
