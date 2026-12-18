# How Crest uses Apple's Keychain

On Mac and iOS, Crest stores saved passwords in Apple's Keychain, not in its
own files. Chromium's password manager is off, so both engines use the same
passwords.

## One item per login

Each login is its own Keychain item of type *generic password*:

| Keychain field | What Crest puts there |
|---|---|
| Service (`kSecAttrService`) | `com.pauldavis.crest.space.<space-id>.credential` |
| Account (`kSecAttrAccount`) | The login's random ID, not the username |
| Generic (`kSecAttrGeneric`) | Metadata as JSON: sites, username, title, dates, Space |
| Secret (`kSecValueData`) | The password |
| Label (`kSecAttrLabel`) | `Crest Password` |

- All logins of a Space share its service. Service and account together
  identify one login, so a Space can hold many, even for the same site.
- The JSON is Crest's own format. The Keychain accepts any bytes there and
  can't search inside them.
- A login has the site it was saved for, plus up to 24 the user can add.
- Notes and one-time-code keys are in a second item with the same account. Its
  service ends in `.credential-extras`.

## Filling a login

1. Crest reads the metadata of all logins in the Space, without passwords.
2. Crest picks the logins that match the page's site.
3. The user chooses one and authenticates, and Crest reads that item's password.

## Spaces and groups

- Each Space has its own logins. A Space and its Sub-Spaces share theirs, and
  new ones are saved under the primary Space.
- Crest enforces this separation, not the Keychain: Crest can technically read
  the items of all its Spaces.
- Private windows can't read or save passwords.

## Protection

- The system encrypts the items. Crest adds no encryption of its own.
- Items belong to Crest's access group, which is tied to the app's signature,
  so other apps can't normally read them.
- Items are readable only while the device is unlocked
  (`kSecAttrAccessibleWhenUnlocked`).

Crest, not the Keychain, asks for Touch ID, Face ID or the device password:

| Action | Asks? |
|---|---|
| Fill a saved password | Yes, unless turned off |
| Fill only a username or a one-time code | No |
| View a password in the password settings | Yes |
| Export passwords (the file is readable text) | Yes |
| Fill a payment card | Yes |
| Open a locked Space | Yes |

The switch for filling passwords is in Settings → Autofill. It applies to all
Spaces on the device, doesn't sync, is on by default, and asks before it turns
off. It also covers HTTP sign-ins (basic auth), which Crest otherwise answers
with a saved login by itself.

## Sync

- Passwords sync through iCloud Keychain, never through Crest's CloudKit sync.
- **Sync with iCloud Keychain** is set per Space (shared within a group) and is
  on by default for ordinary Spaces. It sets `kSecAttrSynchronizable` on each
  item.
- Crest's "never sync" setting doesn't change this. To keep passwords on the
  device, turn off **Sync with iCloud Keychain** too.

## Code

- [KeychainCredentialVault.swift](../CrestShared/Application/Credentials/Keychain/KeychainCredentialVault.swift): reads and writes a Space's logins
- [CredentialKeychainCodec.swift](../CrestShared/Application/Credentials/Keychain/Services/CredentialKeychainCodec.swift): turns a login into a Keychain item
- [CredentialDescriptor.swift](../CrestShared/Domain/BrowserCredential/Models/CredentialDescriptor.swift): the metadata fields
- [SecurityCredentialKeychainStore+CredentialKeychainStoring.swift](../CrestShared/Infrastructure/Credentials/Keychain/SecurityCredentialKeychainStore+CredentialKeychainStoring.swift): the Keychain calls
- [CredentialSensitiveAccess.swift](../CrestShared/Infrastructure/Credentials/CredentialSensitiveAccess.swift): asks for authentication in settings and for cards
- [BrowserStore+Credentials.swift](../CrestShared/Application/BrowserStore/BrowserStore+Credentials.swift): asks for authentication before a password fill
