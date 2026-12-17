using CrestCore.Contracts;

namespace CrestCore.Application;

/// The rows of the session's table format (see `SessionTables`): one row for
/// the session's own members, one per Space, one per record of each Space's
/// lists, and the flag that says which format the file uses. A build that
/// predates them never reads them.
internal sealed partial class SqliteConnection {
    #region Static Variables

    private const string FormatTable = "session_format";
    private const string MetaTable = "session_meta";
    private const string SpaceTable = "session_space";

    #endregion

    #region Actions - Session tables

    /// The tables the session's table format keeps, as `CREATE` statements.
    internal static IEnumerable<string> SessionTableStatements => [
        $"CREATE TABLE IF NOT EXISTS {FormatTable} (id INTEGER PRIMARY KEY CHECK (id = 0), tables INTEGER NOT NULL)",
        $"CREATE TABLE IF NOT EXISTS {MetaTable} (id INTEGER PRIMARY KEY CHECK (id = 0), data BLOB NOT NULL)",
        $"CREATE TABLE IF NOT EXISTS {SpaceTable} (space TEXT PRIMARY KEY, position INTEGER NOT NULL, data BLOB NOT NULL)",
        .. SessionRecordTable.All.Select(table => $"CREATE TABLE IF NOT EXISTS {table.Name} "
            + "(space TEXT NOT NULL, position INTEGER NOT NULL, data BLOB NOT NULL, PRIMARY KEY (space, position))")
    ];

    public void CreateSessionTables() {
        foreach (string table in SessionTableStatements) Execute(table);
    }

    /// Whether the file keeps its session in tables. A file without the flag,
    /// such as one an earlier build wrote, keeps it in parts.
    public bool ReadUsesSessionTables() {
        if (!HoldsTable(FormatTable)) return false;
        bool tables = false;
        Rows($"SELECT tables FROM {FormatTable}", statement => tables = Sqlite.sqlite3_column_int(statement, 0) != 0);
        return tables;
    }

    public void WriteUsesSessionTables(bool tables) {
        Execute($"DELETE FROM {FormatTable}");
        Insert($"INSERT INTO {FormatTable}(id, tables) VALUES(0,?)",
            statement => Checked(Sqlite.sqlite3_bind_int64(statement, 1, tables ? 1 : 0)));
    }

    /// The session's own members, or null while the tables hold no session.
    public byte[]? ReadSessionMeta() {
        byte[]? data = null;
        Rows($"SELECT data FROM {MetaTable}", statement => data = Sqlite.ColumnBlob(statement, 0));
        return data;
    }

    public void WriteSessionMeta(byte[] data) {
        Execute($"DELETE FROM {MetaTable}");
        Insert($"INSERT INTO {MetaTable}(id, data) VALUES(0,?)", statement => Checked(Sqlite.BindBlob(statement, 1, data)));
    }

    /// Each Space's row, first to last. A row whose identity does not read is
    /// damage.
    public IReadOnlyList<(Guid Space, byte[] Data)> ReadSessionSpaces() {
        var spaces = new List<(Guid, byte[])>();
        Rows($"SELECT space, data FROM {SpaceTable} ORDER BY position", statement => spaces.Add(
            (Identity(statement, 0) ?? throw new StorageException(StorageFailure.Damaged, "A stored Space has no identity."),
                Sqlite.ColumnBlob(statement, 1))));
        return spaces;
    }

    public void WriteSessionSpace(Guid space, int position, byte[] data) =>
        Insert($"INSERT INTO {SpaceTable}(space, position, data) VALUES(?,?,?) "
            + "ON CONFLICT(space) DO UPDATE SET position=excluded.position, data=excluded.data", statement => {
                Bind(statement, 1, Spelling(space));
                Checked(Sqlite.sqlite3_bind_int64(statement, 2, position));
                Checked(Sqlite.BindBlob(statement, 3, data));
            });

    /// Removes a Space's row and every row of its records.
    public void RemoveSessionSpace(Guid space) {
        foreach (string table in SessionRecordTable.All.Select(table => table.Name).Append(SpaceTable))
            Insert($"DELETE FROM {table} WHERE space=?", statement => Bind(statement, 1, Spelling(space)));
    }

    /// The rows of `table`, by Space, each Space's in list order. Positions
    /// count from the end of the list and must leave no gap.
    public IReadOnlyDictionary<Guid, List<byte[]>> ReadSessionRecords(string table) {
        var rows = new Dictionary<Guid, List<byte[]>>();
        Rows($"SELECT space, position, data FROM {table} ORDER BY space, position DESC", statement => {
            var space = Identity(statement, 0) ?? throw new StorageException(StorageFailure.Damaged, $"A row of {table} has no Space.");
            if (!rows.TryGetValue(space, out var list)) rows[space] = list = [];
            list.Add(Sqlite.ColumnBlob(statement, 2));
        });
        return rows;
    }

    /// Checks that the rows of `table` count down to 0 for every Space.
    public void RequireContiguousSessionRecords(string table) {
        Rows($"SELECT COUNT(*) FROM (SELECT space FROM {table} GROUP BY space HAVING MAX(position) + 1 != COUNT(*))", statement => {
            if (Sqlite.sqlite3_column_int(statement, 0) != 0)
                throw new StorageException(StorageFailure.Damaged, $"The rows of {table} leave a gap.");
        });
    }

    public void WriteSessionRecord(string table, Guid space, int position, byte[] data) =>
        Insert($"INSERT INTO {table}(space, position, data) VALUES(?,?,?) "
            + "ON CONFLICT(space, position) DO UPDATE SET data=excluded.data", statement => {
                Bind(statement, 1, Spelling(space));
                Checked(Sqlite.sqlite3_bind_int64(statement, 2, position));
                Checked(Sqlite.BindBlob(statement, 3, data));
            });

    /// Removes the rows of `table` for `space` at `count` and beyond.
    public void TrimSessionRecords(string table, Guid space, int count) =>
        Insert($"DELETE FROM {table} WHERE space=? AND position>=?", statement => {
            Bind(statement, 1, Spelling(space));
            Checked(Sqlite.sqlite3_bind_int64(statement, 2, count));
        });

    /// Empties every table of the format but its flag.
    public void ClearSessionTables() {
        foreach (string table in SessionRecordTable.All.Select(table => table.Name).Append(SpaceTable).Append(MetaTable))
            Execute($"DELETE FROM {table}");
    }

    private bool HoldsTable(string name) => Query("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?", statement => {
        Bind(statement, 1, name);
        int result = Sqlite.sqlite3_step(statement);
        if (result is not (Sqlite.Row or Sqlite.Done)) throw Failure(result);
        return result == Sqlite.Row;
    });

    #endregion
}
