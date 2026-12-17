import Foundation

extension SessionFormatChanged {
    /// The session file changed its storage format. Nothing on screen keeps
    /// it: Settings reads its page again when it sees this change.
    @MainActor func apply(to state: CoreState) {}
}
