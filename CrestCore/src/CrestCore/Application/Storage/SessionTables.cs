using System.Buffers;
using System.Text.Json;
using System.Text.Json.Nodes;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// The session as rows of tables, a format this fork offers in place of the
/// `core` and `history.` parts while the device never syncs: a row for the
/// session's own members, one per Space, and one per record of each Space's
/// lists (see `SessionRecordTable`). Each holds the record as the parts encode
/// it, so both formats store the same values, and a save writes only the rows
/// whose records changed since the session the file holds. Earlier builds do
/// not read it. The caller holds the transaction a write belongs to.
internal sealed class SessionTables(SqliteConnection connection) {
    #region Actions - Writing

    /// Writes what `next` changed since `written`, the session the tables hold,
    /// or all of it when they hold none.
    internal void Write(SessionState? written, SessionState next) {
        if (written is null || !SameMembers(written, next))
            connection.WriteSessionMeta(Utf8(StoredSessionCodec.EncodeStored(next with { Spaces = [] })));
        var before = written?.Spaces.Select((space, index) => (space, index)).ToDictionary(entry => entry.space.Id) ?? [];
        for (int position = 0; position < next.Spaces.Count; position++) {
            var space = next.Spaces[position];
            SpaceState? earlier = before.TryGetValue(space.Id, out var held) ? held.space : null;
            if (ReferenceEquals(earlier, space)) continue;
            if (earlier is null || held.index != position || !SameMembers(earlier, space))
                connection.WriteSessionSpace(space.Id, position, Utf8(StoredSessionCodec.Encode(Bare(space))));
            foreach (var table in SessionRecordTable.All) table.Write(connection, earlier, space);
        }
        var staying = next.Spaces.Select(space => space.Id).ToHashSet();
        foreach (var gone in before.Keys.Where(id => !staying.Contains(id))) connection.RemoveSessionSpace(gone);
    }

    /// Writes all of `session` into tables that may hold another.
    internal void Replace(SessionState session) {
        connection.ClearSessionTables();
        Write(null, session);
    }

    #endregion

    #region Actions - Reading

    /// The session the tables hold, with the synced fields version it was
    /// saved with, or null while they hold none. Throws `StorageException`
    /// or a decoding error when a row does not read.
    internal (SessionState Session, int SyncedFieldsVersion)? Read() {
        if (connection.ReadSessionMeta() is not { } meta) return null;
        var document = Parse(meta);
        int version = StoredSessionCodec.StoredSyncedFieldsVersion(document);
        var session = StoredSessionCodec.DecodeSession(document);
        var records = SessionRecordTable.All.Select(table => {
            connection.RequireContiguousSessionRecords(table.Name);
            return (Table: table, Rows: connection.ReadSessionRecords(table.Name));
        }).ToArray();
        var spaces = connection.ReadSessionSpaces().Select(row => {
            var space = StoredSessionCodec.DecodeSpace(Parse(row.Data));
            if (space.Id != row.Space) throw new StorageException(StorageFailure.Damaged, "A stored Space names another.");
            foreach (var (table, rows) in records) space = table.Place(space, rows.TryGetValue(space.Id, out var list) ? list : []);
            return space;
        }).ToArray();
        return (session with { Spaces = spaces }, version);
    }

    #endregion

    #region Actions - Encoding

    /// `value` as the bytes a row holds.
    internal static byte[] Utf8(JsonNode value) {
        var buffer = new ArrayBufferWriter<byte>(256);
        using (var writer = new Utf8JsonWriter(buffer)) value.WriteTo(writer);
        return buffer.WrittenSpan.ToArray();
    }

    /// The value a row's bytes hold.
    internal static JsonNode Parse(byte[] data) =>
        JsonNode.Parse(data, documentOptions: JsonDepth.Session.Options) ?? throw new JsonException("A stored row holds nothing.");

    /// Whether the session's own members, which its row holds, are the same.
    private static bool SameMembers(SessionState written, SessionState next) =>
        written.DefaultSpaceId == next.DefaultSpaceId && written.DisposableSeedMarker == next.DisposableSeedMarker
        && written.SpaceDeletions.SequenceEqual(next.SpaceDeletions) && Equals(written.AppPreferences, next.AppPreferences);

    /// Whether the Space's own members, which its row holds, are the same.
    private static bool SameMembers(SpaceState written, SpaceState next) =>
        written.OwnProfileId == next.OwnProfileId && written.Settings.Equals(next.Settings) && Equals(written.Membership, next.Membership);

    /// The Space without the lists its records' rows hold.
    private static SpaceState Bare(SpaceState space) =>
        space with { Folders = [], Tabs = [], SplitGroups = [], ArchivedTabs = [], History = [] };

    #endregion
}
