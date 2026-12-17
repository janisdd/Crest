using System.Text.Json.Nodes;

using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// A device that never syncs keeps its sync journal empty on disk, stages
/// nothing, and cannot turn iCloud sync on, across a relaunch. Turning it
/// off stages the session again.
public sealed partial class BrowserContractsTests {
    #region Actions - Tests

    [Fact]
    public void ADeviceThatNeverSyncsKeepsAnEmptyJournalAndKeepsICloudSyncOff() {
        using var directory = new StorageDirectory();
        using (var stored = StoredSyncing(directory, SavedSession().Document)) {
            Assert.True(stored.Sync.Snapshot.RecordCount > 0);

            var status = SyncStatus(stored.App.Send(new SetNeverSync(true)));
            Assert.True(status.NeverSyncs);
            Assert.False(status.IsEnabled);
            Assert.Equal(0, stored.Sync.Snapshot.RecordCount);
            Assert.Empty(JournalOnDisk()["records"]!.AsArray());
            Assert.False(SyncStatus(stored.App.Send(new SetCloudSyncEnabled(true))).IsEnabled);
        }

        using var app = new CrestApp(new AppConfiguration(directory.Path, DevicePlatform.Desktop));
        _ = TestWorkspaces.OpenStored(app);
        // The launch stages nothing.
        app.StoredSync!.Flush();
        Assert.Equal(0, app.StoredSync.Snapshot.RecordCount);
        var relaunched = SyncStatus(app.Send(new ConfigureCloudSync(CanReachCloud: true)));
        Assert.True(relaunched.NeverSyncs);
        Assert.False(relaunched.IsEnabled);

        Assert.False(SyncStatus(app.Send(new SetNeverSync(false))).NeverSyncs);
        app.StoredSync.Flush();
        Assert.True(app.StoredSync.Snapshot.RecordCount > 0);

        JsonNode JournalOnDisk() => JsonNode.Parse(StoredParts(directory.File)["journal"])!;
    }

    #endregion

    #region Mutators

    private static CloudSyncStatus SyncStatus(IReadOnlyList<Change> changes) =>
        Assert.Single(changes.OfType<CloudSyncAdvanced>()).Status;

    #endregion
}
