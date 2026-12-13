# HotSkins

HotSkins creates Apple Wallet-style card artwork files from a photo and exports
them through the iOS Files picker.

The standard iOS build does not access or modify Apple Wallet. The
Hotd0g/HDWallet sources remain in the repository but are excluded from the
ordinary app target: standard iOS signing does not grant access to Wallet's
private files or cache.

See [`HotSkin/README.md`](HotSkin/README.md) for Xcode, unsigned IPA, signed IPA,
and GitHub Actions build instructions, along with platform limitations.

## Credits

- [AirCard-iOS](https://github.com/mak5er/aircard-ios) — artwork generation
  and Wallet-format references.
- hotd0g authors and contributors — source retained in this repository, but
  not compiled into the standard iOS app.

## Limitation

The standard app target does not bypass the iOS sandbox. Apple signing
certificates and Enterprise provisioning do not authorize access to Wallet's
private files. The app exports artwork files only; it does not claim to update
installed Wallet cards.
