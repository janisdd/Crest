using CrestCore.Application;

namespace CrestCore.Contracts;

/// The person chose whether this device never syncs, which the device store
/// keeps for the next launch. Turning it on turns iCloud sync off, as
/// `SetCloudSyncEnabled` does, keeps it off, stops staging the sync journal
/// and saves the journal empty. Turning it off stages the session again but
/// leaves iCloud sync off. Answers `CloudSyncAdvanced` with the steps that
/// turning sync off takes.
public sealed record SetNeverSync(bool NeverSyncs) : Intent {
    #region Actions - Routing

    /// Runs outside the app's turns, as the cloud sync intents do.
    internal override IReadOnlyList<Change> Route(CrestApp app) => app.KeepNeverSyncs(NeverSyncs);

    #endregion
}
