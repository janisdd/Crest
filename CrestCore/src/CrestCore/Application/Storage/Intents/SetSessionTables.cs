using CrestCore.Application;

namespace CrestCore.Contracts;

/// The person chose whether the session file keeps its session in tables,
/// which write only what changed, or in the parts every release reads. Only a
/// device that never syncs may choose the tables; see
/// `CrestApp.KeepSessionTables`.
public sealed record SetSessionTables(bool UsesTables) : Intent {
    #region Actions - Routing

    /// Runs outside the app's turns: the file keeps a lock of its own.
    internal override IReadOnlyList<Change> Route(CrestApp app) => app.KeepSessionTables(UsesTables);

    #endregion
}
