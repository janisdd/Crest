import Foundation

// MARK: - Types

/// How the bar a page's card carries is drawn: its geometry, whether its
/// field wears the address field's own surface, and what it lies on.
struct BrowserPageCardBarStyle: Equatable, Sendable {
    /// A split's card bar with the address bar on top: the sidebar's own
    /// field, on the Space's color.
    static let framed = BrowserPageCardBarStyle(
        metrics: .pageCard, dressesField: true, hostsDeveloperToolbar: false)
    /// A slim bar inside the card, on the page's own ground: the address
    /// reads as plain text, and a hairline parts the bar from the page.
    static let compact = BrowserPageCardBarStyle(
        metrics: .compactCard, dressesField: false, hostsDeveloperToolbar: true)

    let metrics: BrowserPageBarMetrics
    /// Whether the field wears the address field's surface, or lies on the
    /// bar as plain text that the pointer highlights.
    let dressesField: Bool
    /// Whether a developer page's toolbar takes the address's place in the
    /// bar, rather than standing in the page below it.
    let hostsDeveloperToolbar: Bool
}

/// Where a window shows a page's address, navigation and site controls: in the
/// sidebar, in a bar along the top of every page's card, or in a slim bar
/// inside every page's card. Stored by name, on this device only.
///
/// The instances below are the one table of what each placement draws.
struct BrowserAddressBarPlacement: Hashable, Sendable, Identifiable {
    // MARK: - Static Variables

    /// The sidebar holds the navigation strip, the address field and the pinned
    /// extensions above the tabs.
    static let sidebar = BrowserAddressBarPlacement(
        name: "sidebar", title: "Sidebar", showsBarInPageCards: false, lonePageCarriesCardBar: false,
        palettesDropFromBar: false, cardBar: .framed)

    /// Every page's card carries the bar along its top edge, one bar per card
    /// in a split, and the sidebar keeps only what is not the page's.
    static let top = BrowserAddressBarPlacement(
        name: "top", title: "Top", showsBarInPageCards: true, lonePageCarriesCardBar: false,
        palettesDropFromBar: true, cardBar: .framed)

    /// Every page's card, a lone one too, carries a slim bar inside its top
    /// edge, and the sidebar keeps only what is not the page's.
    static let compact = BrowserAddressBarPlacement(
        name: "compact", title: "Compact", showsBarInPageCards: true, lonePageCarriesCardBar: true,
        palettesDropFromBar: false, cardBar: .compact)

    static let all = [sidebar, top, compact]
    static let standard = sidebar

    // MARK: - Variables

    /// The persisted spelling.
    let name: String
    let title: LocalizedStringResource
    /// Whether each page's card carries the address bar, and the sidebar leaves
    /// out its navigation strip, address field and pinned extensions.
    let showsBarInPageCards: Bool
    /// Whether a lone page's card carries its own bar inside it, as a split's
    /// cards do, rather than the window's bar standing above it.
    let lonePageCarriesCardBar: Bool
    /// Whether the window's palette drops out of the page's bar, or opens
    /// centered over the window, as it does with the address in the sidebar.
    let palettesDropFromBar: Bool
    /// How the cards' bars are drawn.
    let cardBar: BrowserPageCardBarStyle

    var id: String { name }

    // MARK: - Initializers

    private init(
        name: String, title: LocalizedStringResource, showsBarInPageCards: Bool, lonePageCarriesCardBar: Bool,
        palettesDropFromBar: Bool, cardBar: BrowserPageCardBarStyle
    ) {
        self.name = name
        self.title = title
        self.showsBarInPageCards = showsBarInPageCards
        self.lonePageCarriesCardBar = lonePageCarriesCardBar
        self.palettesDropFromBar = palettesDropFromBar
        self.cardBar = cardBar
    }

    // MARK: - Actions - Layout

    /// Whether `cardCount` cards carry bars of their own: a split's cards
    /// while the address bar is on top, and a lone card too where this
    /// placement gives it one.
    func cardsCarryBars(cardCount: Int) -> Bool {
        showsBarInPageCards && (cardCount > 1 || (cardCount == 1 && lonePageCarriesCardBar))
    }

    /// Whether a lone page's card stands below the window's own address bar.
    var bandsLoneCard: Bool {
        showsBarInPageCards && !lonePageCarriesCardBar
    }

    // MARK: - Actions - Persistence

    /// The placement stored as `name`, or nil for a spelling this build does
    /// not know.
    static func named(_ name: String?) -> BrowserAddressBarPlacement? {
        all.first { $0.name == name }
    }

    // MARK: - Actions - Identity

    static func == (lhs: BrowserAddressBarPlacement, rhs: BrowserAddressBarPlacement) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}
