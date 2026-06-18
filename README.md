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

`.cookiePanda(token:apiBaseUrl:locale:rememberDecision:onChange:)`

## Status

Encoder parity-validated on the iPhone simulator (`xcodebuild test`); package
builds for iOS. Granular per-purpose "Customize" screen is a follow-up; the first
surface is Accept-all / Reject-all (consent-only, full Reject parity). ATT prompt
is the app's responsibility — the SDK owns consent only.
