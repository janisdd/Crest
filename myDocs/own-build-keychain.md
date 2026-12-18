# Saving passwords in the Keychain from an own build

A build from `myScripts/build.sh` can't save passwords yet. Crest uses the
*data protection keychain*, which macOS opens only to apps with a Keychain
entitlement that a provisioning profile allows. The build has neither, so macOS
refuses with error `-34018` ("A required entitlement is not present").

Touch ID is separate and works without this. To try password filling in a build
without Keychain access, start it with `CREST_ISOLATED_SESSION=1` and
`CREST_USE_IN_MEMORY_CREDENTIALS=1`. Passwords then stay in memory and are gone
when Crest quits.

## What is needed

| What | Value |
|---|---|
| Developer account | Free or paid; see below |
| Bundle identifier | An own one, such as `de.example.crest` |
| Certificate | Apple Development, from the same team as the profile |
| Provisioning profile | *Mac App Development*, for this identifier, certificate and Mac |
| Entitlements | The three below |

Apple doesn't have to approve anything, unlike for [passkeys](passkeys.md). The
Chromium engine doesn't have to be rebuilt either.

```xml
<key>com.apple.application-identifier</key>
<string>TEAMID.de.example.crest</string>
<key>com.apple.developer.team-identifier</key>
<string>TEAMID</string>
<key>keychain-access-groups</key>
<array>
  <string>TEAMID.de.example.crest</string>
</array>
```

## Which account

| | Free account | Paid membership |
|---|---|---|
| Keychain access for Mac apps | Yes | Yes |
| Profile lifetime | 7 days, then renew it and rebuild | Much longer |
| CloudKit and push | No | Yes |

A free account is enough to try this. For daily use a paid one is better. The
two may have different team IDs, so export the passwords before switching.

## Steps

1. Register the bundle identifier and this Mac in the developer account, and
   create the profile. Xcode does this by itself for a Mac app target with
   automatic signing and the *Keychain Sharing* capability.
2. Check that the profile allows the access group and shows the right team:

   ```bash
   security cms -D -i <profile>
   ```

3. Change the packaging task
   ([chromium-host.py](../.config/mise/tasks/package/chromium-host.py)):
   - Use the own bundle identifier instead of the fixed one.
   - Accept a profile without CloudKit and push, which it requires today.
   - Put the profile at `Contents/embedded.provisionprofile`.
   - Sign the app with the three entitlements. The nested helpers don't need
     them.
4. Let `myScripts/build.sh` pass the identifier and the profile.
5. Build, save a made-up login, quit and reopen Crest, and fill it.

Steps 3 and 4 aren't done yet, and the whole path is untested. Neither touches a
Chromium engine input. Crest's Swift code can stay as it is: it names no access
group, so macOS uses the app's own.

## What to know

- **Service names stay the same.** They keep the `com.pauldavis.crest` prefix.
  The access group, not the name, separates the passwords from those of the
  official app.
- **The official app's passwords aren't visible.** Export them there and import
  them. The export file is readable text, so delete it afterwards.
- **Keep the team and the bundle identifier.** Both are part of the access
  group. After a change, the build can't read the passwords it saved before, so
  export them first.
- **A new bundle identifier has side effects.** The prebuilt engine then keeps
  its encryption key in `Chromium Safe Storage`, the entry other Chromium apps
  share. Websites sign out once, and macOS may ask for the login password.

## Sources

Apple, read on 2026-12-18:

- [TN3137: Mac keychains](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains)
- [TN3125: Provisioning profiles](https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles)
- [Capabilities for macOS apps](https://developer.apple.com/help/account/reference/supported-capabilities-macos/)
- [Create a development profile](https://developer.apple.com/help/account/provisioning-profiles/create-a-development-provisioning-profile/)
- [Developer account overview](https://developer.apple.com/support/compare-memberships/)

Crest:

- [How Crest uses Apple's Keychain](keychain.md)
- [SecurityCredentialKeychainStore+CredentialKeychainStoring.swift](../CrestShared/Infrastructure/Credentials/Keychain/SecurityCredentialKeychainStore+CredentialKeychainStoring.swift): the Keychain calls
- [Crest.entitlements](../CrestMac/Configuration/Crest.entitlements): the official app's entitlements
