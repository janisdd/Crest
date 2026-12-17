using System.Text.Json.Nodes;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// One list every Space keeps, stored in the table format as a row per record:
/// its tabs, folders, split groups, archived tabs or history. A row holds the
/// record as the session file encodes it, and its position counts from the end
/// of the list, so a record added at the front, as a visit is, moves no other
/// row.
internal abstract class SessionRecordTable {
    #region Types

    /// The table of records of type `T`.
    private sealed class Of<T>(string name, Func<SpaceState, IReadOnlyList<T>> list, Func<T, JsonObject> encode,
        Func<JsonNode?, T> decode, Func<SpaceState, IReadOnlyList<T>, SpaceState> placing) : SessionRecordTable(name) where T : class {
        #region Actions - Rows

        internal override void Write(SqliteConnection connection, SpaceState? written, SpaceState space) {
            var next = list(space);
            IReadOnlyList<T> before = written is null ? [] : list(written);
            if (ReferenceEquals(next, before)) return;
            for (int index = 0; index < next.Count; index++) {
                int position = next.Count - 1 - index;
                int earlier = before.Count - 1 - position;
                if (earlier >= 0 && (ReferenceEquals(before[earlier], next[index]) || before[earlier].Equals(next[index]))) continue;
                connection.WriteSessionRecord(Name, space.Id, position, SessionTables.Utf8(encode(next[index])));
            }
            if (before.Count > next.Count) connection.TrimSessionRecords(Name, space.Id, next.Count);
        }

        internal override SpaceState Place(SpaceState space, IReadOnlyList<byte[]> rows) =>
            placing(space, [.. rows.Select(row => decode(SessionTables.Parse(row)))]);

        #endregion
    }

    #endregion

    #region Static Variables

    public static readonly SessionRecordTable Tabs = new Of<TabState>("session_tab", space => space.Tabs, StoredSessionCodec.Encode,
        StoredSessionCodec.DecodeTab, (space, tabs) => space with { Tabs = tabs });

    public static readonly SessionRecordTable Folders = new Of<FolderState>("session_folder", space => space.Folders,
        StoredSessionCodec.Encode, StoredSessionCodec.DecodeFolder, (space, folders) => space with { Folders = folders });

    public static readonly SessionRecordTable SplitGroups = new Of<SplitGroupState>("session_split_group", space => space.SplitGroups,
        StoredSessionCodec.Encode, StoredSessionCodec.DecodeSplitGroup, (space, groups) => space with { SplitGroups = groups });

    public static readonly SessionRecordTable ArchivedTabs = new Of<ArchivedTabState>("session_archived_tab", space => space.ArchivedTabs,
        StoredSessionCodec.Encode, StoredSessionCodec.DecodeArchivedTab, (space, archived) => space with { ArchivedTabs = archived });

    public static readonly SessionRecordTable History = new Of<HistoryEntryState>("session_history", space => space.History,
        StoredSessionCodec.Encode, StoredSessionCodec.DecodeHistoryEntry, (space, history) => space with { History = history });

    public static IReadOnlyList<SessionRecordTable> All { get; } = [Tabs, Folders, SplitGroups, ArchivedTabs, History];

    #endregion

    #region Variables

    /// The SQL table that holds the rows.
    public string Name { get; }

    #endregion

    #region Constructors

    private SessionRecordTable(string name) => Name = name;

    #endregion

    #region Abstract Methods

    /// Writes the rows of `space`'s list that differ from `written`'s, the
    /// same Space as the file holds it, or every row when the file holds none,
    /// and removes the rows past its end.
    internal abstract void Write(SqliteConnection connection, SpaceState? written, SpaceState space);

    /// `space` holding the records `rows` decode to, in list order.
    internal abstract SpaceState Place(SpaceState space, IReadOnlyList<byte[]> rows);

    #endregion
}
