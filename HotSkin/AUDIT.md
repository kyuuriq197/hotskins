# HotSkins / Hotd0g Audit

## Comparison basis

The original HotSkins implementation at the repository baseline and the current
source tree were compared against the Lite replacement commit
`7ad4aee`. The audit covers source files, Xcode build settings, UI flow, and
IPA packaging.

## Lost during the Lite replacement

| Component | Original state | Replacement state | Restoration |
|---|---|---|---|
| `ContentView.swift` carrier UI | File importer, bookmark restore, state and log sections | Replaced by photo export UI | Restored from the original source |
| `SkinModel.cards` | HDWallet card list | Removed | Restored |
| `SkinModel.hasCarrier` | `HDWallet.shared().hasCarrier()` | Removed | Restored |
| Carrier selection | `chooseCarrier` / `pickingCarrier` / file importer | Removed | Restored |
| Card list and thumbnails | `HDWalletCard` cards and preview thumbnails | Removed | Restored |
| Photo-to-card flow | `askPhoto`, queued `applySkins`, cache invalidate, reload | Removed | Restored |
| Xcode Bridging Header | `SWIFT_OBJC_BRIDGING_HEADER=Sources/BridgingHeader.h` | Removed | Restored |
| `HDWallet.m` target inclusion | Compiled through synchronized Sources | Excluded with build-setting override | Inclusion restored |
| `Hotd0gShim.m` target inclusion | Compiled through synchronized Sources | Excluded with build-setting override | Inclusion restored |

## Modified in v1.1 signing work

| Component | Change |
|---|---|
| Marketing version | Set to 1.1 |
| Bundle identifier | `com.kyuuriq197.hotskins` in Debug and Release; user/team can change it in Xcode |
| Development team | No team is pinned |
| Supported platforms | iPhone/iOS only |
| Code signing style | Automatic, with no hard-coded identity or provisioning profile |
| IPA script | Retains unsigned packaging and adds source validation and structure checks |
| Workflow | macOS Intel runner builds and uploads the unsigned archive |

## Preserved original components

- `ContentView.swift`: carrier selection, card discovery, card thumbnails,
  log view, queued work, photo selection, and `applySkins` call.
- `SkinRenderer.swift`: unchanged 11-file renderer:
  4 raster bases at 3x and 2x plus 3 PDF variants.
- `HDWallet.h/.m`: unchanged public interface and implementation:
  carrier bookmark storage, Shortcuts/XPC connection, card listing,
  previews, cache invalidation and skin replacement.
- `Hotd0gShim.h/.m`: unchanged source interfaces and implementations,
  including status/list/read, carrier parsing, LocalStorage `fid=<inode>`
  routes, direct grant traversal, PhotosFileProvider traversal and
  sandbox-extension consume/release declarations.
- `BridgingHeader.h`: imports `Hotd0gShim.h` and `HDWallet.h`.
- `HotSkinApp.swift`: unchanged SwiftUI application entry point.

## iOS compatibility audit

The current source uses iOS 17 SwiftUI APIs in `ContentView` and is built with
`IPHONEOS_DEPLOYMENT_TARGET=17.0`. The original Hotd0g comments claim an iOS
15.0-27.3 exploit compatibility range, but that is vendor/source documentation,
not a result verified by this repository. No private API, framework, service,
symbol or runtime behavior can be promised compatible across every iOS build.

Known compatibility dependencies:

- `NSXPCConnection` service `com.apple.siri.VoiceShortcuts.xpc`
- Private protocol `VCVoiceShortcutManagerXPCInterface` when present
- Private FileProvider and sandbox-extension APIs
- `siriactionsd` availability and entitlements
- Platform response to rewritten bookmark and provider item records
- Private Wallet paths under `/private/var/mobile/Library/Passes`
- XPC service registration and signing behavior

Apple Developer, Apple Development, Apple Distribution and Enterprise
certificates do not automatically grant these privileges. A valid application
profile may install the app, but does not prove that Hotd0g routes succeed.

## Runtime status

No iOS device or Xcode environment was used to claim runtime success here.
Source restoration is complete, but the following remain unverified until
tested on a target device:

- XPC connection
- carrier bookmark parsing
- grant acquisition
- card discovery
- preview reading
- skin writing
- cache invalidation
- behavior of third-party signing tools
- iOS versions outside the build environment

When a route fails, the original `HDWallet` and shim log and error states remain
the source of truth. The implementation does not replace failures with fake
success values.
