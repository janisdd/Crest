import SwiftUI

/// Back and forward for a page bar's page: the same controls, history menus
/// and shortcuts the sidebar's strip shows for a tab, drawn side by side
/// beside the address field.
///
/// Where they stand on the Space's colors, as the sidebar's strip does, they
/// draw in the scheme the Space's text reads in rather than the window's: a
/// dark Space in a light window would otherwise hide them. On the page's own
/// ground they keep the window's.
struct BrowserPageBarNavigation: View {
    // MARK: - Static Variables

    /// The width back and forward take side by side, drawn with `metrics`.
    static func width(_ metrics: BrowserSidebarNavigationControlMetrics = .pageBar) -> CGFloat {
        metrics.controlSize.width * 2 + metrics.controlSpacing
    }

    // MARK: - Variables

    /// The page the controls act on, read at call time.
    let port: BrowserSidebarNavigationPort
    /// The look of the Space the page belongs to.
    let branding: SpaceBranding?
    /// Whether they stand on the Space's colors and take its scheme.
    var liesOnSpaceColor = true
    var metrics = BrowserSidebarNavigationControlMetrics.pageBar

    var body: some View {
        HStack(spacing: metrics.controlSpacing) {
            BrowserSidebarNavigationHistoryControl(direction: .back, port: port, metrics: metrics)
            BrowserSidebarNavigationHistoryControl(direction: .forward, port: port, metrics: metrics)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(CrestChromeButtonStyle(controlSize: metrics.controlSize))
        .modifier(BrowserPageBarNavigationScheme(liesOnSpaceColor: liesOnSpaceColor, branding: branding))
    }
}

/// The Space's scheme while the controls stand on its colors, else the
/// window's own.
private struct BrowserPageBarNavigationScheme: ViewModifier {
    let liesOnSpaceColor: Bool
    let branding: SpaceBranding?

    @ViewBuilder
    func body(content: Content) -> some View {
        if liesOnSpaceColor {
            content.modifier(SpaceColorScheme(branding: branding))
        } else {
            content
        }
    }
}
