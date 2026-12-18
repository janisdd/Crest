# How Crest uses passkeys

On the Mac, Crest doesn't store passkeys itself. It passes a website's request
to macOS, which shows its own sheet and asks for Touch ID or your password. The
passkeys belong to iCloud Keychain or to another provider, such as a password
manager app.

- Passkeys aren't tied to a Space: any Space can use them for a matching site.
- Crest's setting for authenticating password fills has no effect on them.
- Both engines use the macOS sheet. In Chromium, if the sheet ends without a
  passkey, Chromium's own list follows, with a phone (QR code) or a USB
  security key.

## What has to be true

Crest checks these in order:

1. The build has Apple's passkey entitlement (see below).
2. The Mac is set up for passkeys.
3. The user has allowed it. Crest asks when the first HTTPS page opens, if
   macOS has no decision yet. It can be changed in System Settings → Privacy & Security → Passkeys Access
   for Web Browsers.

Crest shows the result in Settings → Privacy → System permissions → Passkeys.

## Official app and own builds

| | Official Crest | Build from `myScripts/build.sh` |
|---|---|---|
| Passkey entitlement | Yes | No |
| Passkeys stored on the Mac | Yes | No |
| Passkey prompt in Chromium | The macOS sheet | Chromium's own dialog |

An own build is therefore no test of how passkeys work in Crest.

## Getting the entitlement from Apple

The entitlement is `com.apple.developer.web-browser.public-key-credential`. It
lets a browser use passkeys for any website. Apple approves it for a developer
account, so adding it to a build without approval doesn't authorize anything.

### 1. Meet the requirements

Apple asks that the request comes from the **Account Holder** of an
**organization's** developer account. Its page doesn't say whether an individual
account can be approved.

The app must work as a web browser:

- It declares the `http` and `https` schemes in its Info.plist.
- On launch it offers an address field, a search, or bookmarks.
- It opens web addresses directly and shows the page that is really there.

Crest is already built this way.

### 2. Send the request

1. Choose a bundle identifier of your own. `com.pauldavis.crest` belongs to the
   official app's account.
2. Sign in as the Account Holder and fill in
   [Apple's request form](https://developer.apple.com/contact/request/macos-browsers-passkeys/).
3. Wait for Apple's review. If Apple approves, it adds the entitlement to the
   account as a *managed capability*.

### 3. Use it in a build

1. Turn on the capability for your App ID, in Xcode (Signing & Capabilities) or
   on the developer website (Certificates, Identifiers & Profiles).
2. Create a new provisioning profile for that App ID. Check that it contains the
   entitlement, and that it covers your kind of signing (development or
   Developer ID):

   ```bash
   security cms -D -i <profile>
   ```

3. Sign the app with the entitlement and put the profile at
   `Contents/embedded.provisionprofile` inside the app.

`myScripts/build.sh` can't do step 3 yet. It passes neither a profile nor
entitlements to the packaging task
([chromium-host.py](../.config/mise/tasks/package/chromium-host.py)), which
would need changes too: it sets a fixed bundle identifier, accepts entitlements
only for the official product identity, and accepts a profile only if it also
grants CloudKit and push.

## Sources

Apple, read on 2026-12-18 (the request form needs a sign-in, so its questions
aren't covered here):

- [The entitlement and its requirements](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.web-browser.public-key-credential)
- [Provisioning with capabilities](https://developer.apple.com/help/account/reference/provisioning-with-managed-capabilities/)
- [TN3125: Provisioning profiles](https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles)

Crest:

- [PasskeyAccess.cs](../CrestCore/src/CrestCore/Application/Credentials/Queries/PasskeyAccess.cs): the order of the checks
- [BrowserPasskeyAccessSystem.swift](../CrestMac/Infrastructure/BrowserPasskeyAccess/BrowserPasskeyAccessSystem.swift): checks the build for the entitlement
- [Crest.entitlements](../CrestMac/Configuration/Crest.entitlements): the official app's entitlements
- [Chromium README](../CrestEngines/Chromium/README.md): how Chromium hands passkeys to macOS
