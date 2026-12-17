using CrestCore.Contracts;

namespace CrestCore.Application;

public sealed partial class CrestApp {
    #region Actions - Cloud sync

    /// Runs one intent from the cloud transport on the session this core keeps
    /// in its file, on the calling thread, which is the transport's and never
    /// the host's; see `CloudSyncIntent`. A merge or replacement computes
    /// outside the lock and takes it only to commit, before it begins its
    /// journal transaction, so every change it makes joins the pending batch
    /// at once, under the lock, and wakes the host once it lets go. An intent
    /// about the journal alone takes no lock the host's intents wait for.
    /// Answers the intent's receipts: `SyncRecordsSkipped` when it left
    /// records out.
    internal IReadOnlyList<Change> Handle(CloudSyncIntent intent) {
        var session = StoredSyncSession();
        if (device.Identity(session) is null) throw new Rejected(new NoStoredSession());
        try {
            return session.Handle(intent, clock.Now, ids, gate);
        } finally {
            WakeIfOwed();
            WakeForRequestedTurn();
        }
    }

    /// Keeps whether this device never syncs. The device's choice changes
    /// first, so the status iCloud sync answers shows it; turning it on then
    /// turns iCloud sync off and empties the stored session's journal.
    /// Answers the status sync left and the steps the platform takes. Throws
    /// `Rejected` when the transport's state or the emptied journal cannot be
    /// saved.
    internal IReadOnlyList<Change> KeepNeverSyncs(bool never) {
        // The table format keeps no journal a sync could merge into.
        if (!never && storage?.UsesTables == true) return cloudSync.Handle(new SetCloudSyncEnabled(false));
        device.KeepNeverSyncs(never);
        var advanced = cloudSync.Handle(new SetCloudSyncEnabled(false));
        storedSync?.KeepDormant(never);
        return advanced;
    }

    /// Keeps the session file's session in tables (`tables`) or in its parts,
    /// converting what the file holds; see `SessionStorage.UseTables`. Only a
    /// device that never syncs may turn the tables on; asked otherwise, or
    /// with no file, nothing changes. Answers `SessionFormatChanged`, with the
    /// sync status that `KeepsNeverSyncing` changed in. Throws `Rejected` with
    /// `SaveFailed` when the file cannot be converted, leaving it as it was.
    internal IReadOnlyList<Change> KeepSessionTables(bool tables) {
        if (storage is not { } target || tables && !device.NeverSyncs || target.UsesTables == tables) return [];
        try {
            target.UseTables(tables);
        } catch (StorageException error) {
            throw new Rejected(new SaveFailed(error.Reason));
        }
        return [new SessionFormatChanged(tables), .. cloudSync.Handle(new SetCloudSyncEnabled(false))];
    }

    /// Whether the session this core keeps in its file is still the disposable
    /// seed a first launch made.
    private bool StoredSessionIsDisposableSeed() => storedSession is { IsReleased: false, IsDisposableSeed: true };

    /// How many records the stored session's journal holds waiting to upload,
    /// or none before a session is stored.
    private int StoredJournalPendingUploads() => storedSync?.PendingUploads ?? 0;

    /// Whether the stored session's journal holds records waiting to upload,
    /// once every stage queued before the call settled.
    internal bool JournalHoldsUploads() {
        var session = StoredSyncSession();
        storedSync?.Flush();
        return session.Answer(new PendingUploads()).Records.Count > 0;
    }

    /// Returns once every stage of the stored session's journal requested
    /// before the call has committed, failed or been superseded, without
    /// waiting for the host's turn or a coalescing delay, and at once while
    /// the file holds no session. The transport calls this before each upload
    /// batch, so it leaves the save deadlines alone. A host about to stop asks
    /// for `PendingSave` first. This blocks without taking a lock the host's
    /// calls wait for, so the host never calls it on its UI thread.
    public void SettleSync() => storedSync?.Flush();

    /// The session this core keeps in its file, which the cloud transport
    /// syncs. Throws `Rejected` with `NoStoredSession` while the file holds
    /// none, and `StoredSessionClosed` once it closed.
    internal NativeSessionAuthority StoredSyncSession() {
        if (storedSession is not { } session) throw new Rejected(new NoStoredSession());
        if (session.IsReleased) throw new Rejected(new StoredSessionClosed());
        return session;
    }

    #endregion
}
