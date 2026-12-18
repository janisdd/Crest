import SwiftUI

/// Whether this device asks its owner before Crest fills a saved password, in
/// every Space. Turning it off asks them too.
struct BrowserPasswordFillAuthenticationSection: View {
    // MARK: - Variables

    private let preferences = BrowserAppPreferenceStore.shared

    @State private var isChanging = false

    var body: some View {
        Section {
            Toggle(isOn: isOn) {
                Text(BrowserSpaceLockMethod.current.fillToggleTitle)
            }
            .disabled(isChanging)
            .accessibilityIdentifier("authenticates-password-fills")
        } footer: {
            CrestFormFootnote("Applies to all Spaces on this device.")
        }
    }

    /// The choice as the core keeps it, so the toggle stays on until the
    /// person authenticated to turn it off.
    private var isOn: Binding<Bool> {
        Binding {
            preferences.authenticatesPasswordFills
        } set: { authenticates in
            guard !isChanging else { return }
            isChanging = true
            Task { @MainActor in
                defer { isChanging = false }
                try? await preferences.setAuthenticatesPasswordFills(authenticates)
            }
        }
    }
}

#if DEBUG
    #Preview {
        Form { BrowserPasswordFillAuthenticationSection() }
            .formStyle(.grouped)
            .frame(width: 480)
    }
#endif
