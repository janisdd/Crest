# My Changelog

## 2026-12-17

- **New: Never Sync.** Settings → Sync has a "Never Sync" toggle above "Sync with iCloud". Turning it on turns iCloud sync off and keeps it locked off, empties the sync journal and stops all further journal writes, so Crest writes less to disk. Turning it off rebuilds the journal from the current session but leaves iCloud sync off. Turning sync back on afterwards may bring back tabs closed in the meantime and items deleted on other devices, because the deletion history from the Never Sync period is lost.
