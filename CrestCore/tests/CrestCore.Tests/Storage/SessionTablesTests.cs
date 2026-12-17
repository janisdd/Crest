using System.Text.Json.Nodes;

using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// The table format holds the same session as the parts, both ways and across
/// a relaunch, writes only the rows an edit changed, keeps a recovery copy
/// that restores, and is open only to a device that never syncs, which it
/// keeps from syncing again.
public sealed partial class BrowserContractsTests {
    #region Actions - Tests

    [Fact]
    public void TheTableFormatHoldsTheSameSessionBothWaysAndOnlyWhileTheDeviceNeverSyncs() {
        using var directory = new StorageDirectory();
        var document = WithRecords(SavedSession().Document);
        string original;
        using (var stored = StoredSyncing(directory, document)) {
            // A device that may sync keeps the parts.
            Assert.Empty(stored.App.Send(new SetSessionTables(true)));
            Assert.False(stored.App.Storage!.UsesTables);

            stored.App.Send(new SetNeverSync(true));
            var changes = stored.App.Send(new SetSessionTables(true));
            Assert.True(Assert.Single(changes.OfType<SessionFormatChanged>()).UsesTables);
            Assert.True(SyncStatus(changes).KeepsNeverSyncing);
            // Never Sync stays on while the tables hold the session.
            Assert.True(SyncStatus(stored.App.Send(new SetNeverSync(false))).NeverSyncs);

            original = Encoded(stored.Session.Current);
            Assert.DoesNotContain(StoredParts(directory.File).Keys, part => part == "core" || part.StartsWith("history.", StringComparison.Ordinal));
        }

        using (var tables = Relaunched(directory)) {
            Assert.True(tables.App.Storage!.UsesTables);
            Assert.Equal(original, Encoded(tables.Session.Current));
            Assert.False(Assert.Single(tables.App.Send(new SetSessionTables(false)).OfType<SessionFormatChanged>()).UsesTables);
        }

        Assert.Contains("core", StoredParts(directory.File).Keys);
        using var parts = Relaunched(directory);
        Assert.False(parts.App.Storage!.UsesTables);
        Assert.Equal(original, Encoded(parts.Session.Current));
        Assert.False(SyncStatus(parts.App.Send(new SetNeverSync(false))).NeverSyncs);
    }

    [Fact]
    public void AnEditInTheTableFormatWritesOnlyTheRowsItChanged() {
        using var directory = new StorageDirectory();
        var document = SavedSession().Document;
        using var stored = StoredSyncing(directory, document);
        stored.App.Send(new SetNeverSync(true));
        stored.App.Send(new SetSessionTables(true));
        // Every row the core writes from here on leaves a `log.` part naming its table.
        using (var connection = SqliteConnection.Open(directory.File, Sqlite.OpenReadWrite)) {
            foreach (string table in SessionRecordTable.All.Select(table => table.Name).Concat(["session_meta", "session_space"]))
                foreach (var operation in new[] { "INSERT", "UPDATE" })
                    connection.Execute($"CREATE TRIGGER log_{table}_{operation} AFTER {operation} ON {table} "
                        + $"BEGIN INSERT INTO checkpoint(part, data) VALUES ('log.{table}.' || hex(randomblob(8)), x'01'); END");
        }

        stored.App.Send(Renaming(stored.Workspace, document["session"]!, "Only the title"));
        Flush(stored.App);

        var written = StoredParts(directory.File).Keys.Where(part => part.StartsWith("log.", StringComparison.Ordinal))
            .Select(part => part["log.".Length..part.LastIndexOf('.')]).ToArray();
        Assert.Equal(["session_tab"], written);
        using var relaunched = Relaunched(directory);
        Assert.Equal("Only the title", relaunched.Session.Current.Spaces[0].Tabs[0].CustomTitle);
    }

    [Fact]
    public void ARecoveryCopyInTheTableFormatRestoresTheSession() {
        using var directory = new StorageDirectory();
        string original;
        using (var stored = StoredSyncing(directory, SavedSession().Document)) {
            stored.App.Send(new SetNeverSync(true));
            stored.App.Send(new SetSessionTables(true));
            original = Encoded(stored.Session.Current);
        }
        // A launch keeps the file as it loaded it as the recovery copy.
        using (Relaunched(directory)) { }

        CrestApp.RestoreRecoveryCheckpoint(new AppConfiguration(directory.Path, DevicePlatform.Desktop));
        using var restored = Relaunched(directory);
        Assert.True(restored.App.Storage!.UsesTables);
        Assert.Equal(original, Encoded(restored.Session.Current));
    }

    #endregion

    #region Mutators

    /// The app over `directory` as a launch opens it.
    private static StoredSync Relaunched(StorageDirectory directory) {
        var app = new CrestApp(new AppConfiguration(directory.Path, DevicePlatform.Desktop));
        var (workspace, _) = TestWorkspaces.OpenStored(app);
        return new(app, workspace, app.Workspace(workspace), app.StoredSync!);
    }

    private static string Encoded(SessionState session) => StoredSessionCodec.Encode(session).ToJsonString();

    /// `document` with more tabs and some history in its first Space, so the
    /// order of records is kept.
    private static JsonObject WithRecords(JsonObject document) {
        var space = document["session"]!["spaces"]![0]!.AsObject();
        var tab = StoredSessionCodec.DecodeTab(space["tabs"]![0]);
        var tabs = space["tabs"]!.AsArray();
        foreach (int index in Enumerable.Range(1, 3))
            tabs.Add(StoredSessionCodec.Encode(tab with { Id = Guid.NewGuid(), Title = $"Tab {index}", Url = $"https://example.com/{index}" }));
        var visited = DateTimeOffset.UnixEpoch.AddYears(55);
        space["history"] = new JsonArray([.. Enumerable.Range(0, 5).Select(index => (JsonNode)StoredSessionCodec.Encode(
            new HistoryEntryState(Guid.NewGuid(), $"https://visited.example/{index}", $"Visit {index}", visited, visited.AddMinutes(index), index + 1)))]);
        return document;
    }

    #endregion
}
