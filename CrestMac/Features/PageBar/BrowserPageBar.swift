import SwiftUI

/// The bar a page carries: back and forward with whatever follows them, its
/// address field with the page's pinned extensions after it, and whatever the
/// window puts at its ends. A Quick Window's toolbar is one, and so is the bar along the top of
/// each page's card in a window with the address bar on top; each window
/// brings its own field, since only a Quick Window edits its address in place.
struct BrowserPageBar<
    Field: View, Extensions: View, LeadingAccessory: View, NavigationAccessory: View, TrailingAccessory: View
>: View {
    // MARK: - Variables

    let metrics: BrowserPageBarMetrics
    /// The room the bar leaves at its leading edge for the window's own
    /// buttons where they stand over it, beyond the metrics' padding. AppKit
    /// keeps the buttons in the window's leading corner, which is the top
    /// right in a right-to-left layout, so the room is leading either way.
    let windowControlsClearance: CGFloat
    /// The page back and forward act on.
    let port: BrowserSidebarNavigationPort
    /// The look of the Space the page belongs to.
    let branding: SpaceBranding?
    /// Whether the bar lies on the Space's colors, whose scheme its back and
    /// forward then take.
    let liesOnSpaceColor: Bool
    /// Whether the whole of the field's area keeps its presses, or only the
    /// controls in it, so a press on its empty parts moves the window.
    let fieldKeepsItsArea: Bool
    private let field: Field
    private let extensions: Extensions
    private let leadingAccessory: LeadingAccessory
    private let navigationAccessory: NavigationAccessory
    private let trailingAccessory: TrailingAccessory

    // MARK: - Initializers

    init(
        metrics: BrowserPageBarMetrics,
        windowControlsClearance: CGFloat = 0,
        port: BrowserSidebarNavigationPort,
        branding: SpaceBranding?,
        liesOnSpaceColor: Bool = true,
        fieldKeepsItsArea: Bool = true,
        @ViewBuilder field: () -> Field,
        @ViewBuilder extensions: () -> Extensions = { EmptyView() },
        @ViewBuilder leadingAccessory: () -> LeadingAccessory = { EmptyView() },
        @ViewBuilder navigationAccessory: () -> NavigationAccessory = { EmptyView() },
        @ViewBuilder trailingAccessory: () -> TrailingAccessory = { EmptyView() }
    ) {
        self.metrics = metrics
        self.windowControlsClearance = windowControlsClearance
        self.port = port
        self.branding = branding
        self.liesOnSpaceColor = liesOnSpaceColor
        self.fieldKeepsItsArea = fieldKeepsItsArea
        self.field = field()
        self.extensions = extensions()
        self.leadingAccessory = leadingAccessory()
        self.navigationAccessory = navigationAccessory()
        self.trailingAccessory = trailingAccessory()
    }

    // MARK: - Actions - Drawing

    var body: some View {
        HStack(spacing: metrics.spacing) {
            leadingAccessory
            HStack(spacing: 0) {
                BrowserPageBarNavigation(
                    port: port, branding: branding, liesOnSpaceColor: liesOnSpaceColor, metrics: metrics.navigation)
                navigationAccessory
            }
            BrowserPageBarFieldLayout(
                fieldMinimumWidth: metrics.fieldMinimumWidth,
                widthBeforeExtensions: metrics.widthBeforeExtensions,
                spacing: metrics.spacing
            ) {
                field
                    // The field sits under the title bar. A drag across it
                    // selects its text, while the strip around it still moves
                    // the window. A field that leaves its empty parts to the
                    // window has its controls keep their own presses.
                    .background {
                        if fieldKeepsItsArea {
                            BrowserWindowTitleBarControlArea()
                                .accessibilityHidden(true)
                        }
                    }
                    .environment(\.guardsTitleBarInput, !fieldKeepsItsArea)
                extensions
                    .background {
                        BrowserWindowTitleBarControlArea()
                            .accessibilityHidden(true)
                    }
            }
            .layoutPriority(1)
            trailingAccessory
                .background {
                    BrowserWindowTitleBarControlArea()
                        .accessibilityHidden(true)
                }
                .layoutPriority(1)
        }
        .environment(\.guardsTitleBarInput, true)
        .padding(.leading, metrics.leadingPadding + windowControlsClearance)
        .padding(.trailing, metrics.trailingPadding)
        .padding(.top, metrics.topPadding)
        .padding(.bottom, metrics.bottomPadding)
        .frame(maxWidth: .infinity)
        .frame(height: metrics.height)
    }
}
