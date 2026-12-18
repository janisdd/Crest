# My Changelog

## 2026-12-18

- **New: Touch ID before filling passwords.** Crest asks for Touch ID, Face ID or your device password before it fills a saved password: when you choose a login, on the password page of a two-step sign-in, and before it answers an HTTP sign-in (basic auth) with a saved login. Settings → Autofill has a switch for it that applies to all Spaces on this device. It is on by default, and turning it off asks you too. Cancelling fills nothing; an HTTP sign-in then shows its normal login dialog. Filling only a username or a one-time code doesn't ask. A device without a password can't authenticate, so Crest can't fill there while the switch is on. Mac and iOS only.

## 2026-12-17

- **New: Never Sync.** Settings → Sync has a "Never Sync" toggle above "Sync with iCloud". Turning it on turns iCloud sync off and keeps it locked off, empties the sync journal and stops all further journal writes, so Crest writes less to disk. Turning it off rebuilds the journal from the current session but leaves iCloud sync off. Turning sync back on afterwards may bring back tabs closed in the meantime and items deleted on other devices, because the deletion history from the Never Sync period is lost.
- **Improved: Fewer disk writes from title and icon changes.** When a page changes its title or badges its icon (unread counters, timers), Crest now waits up to 5 minutes before saving it instead of 10 seconds. Quitting, backgrounding or any other edit still saves it right away; only a crash can lose the latest titles and icons, which come back when the pages reload.
- **New: Use New Storage Format.** Settings → General → Developer has a "Use New Storage Format" switch (Mac only), available only while Never Sync is on. It keeps the session in SQLite tables with one row per Space, tab, folder, split group, archived tab and history entry, so a change rewrites only its own rows instead of the whole session blob. Switching converts the current session in one transaction, in either direction. While it's on, Never Sync is locked on. Older Crest builds (and upstream Crest) can't read this format: turn it off before running one.
