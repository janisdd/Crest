import SwiftUI

/// The address field in a page card's bar: the card's own page, its lock,
/// address, Copy URL, reload and Site Controls, dressed as the sidebar's field
/// is. Undressed, Copy Link stands before the address, and reload and Site
/// Controls leave the field for the bar, beside its navigation and after its
/// pinned extensions. A click anywhere on it opens the window's command palette
/// over it, which is where the address is edited. A developer page keeps its
/// full-URL field in its own toolbar, where it has the card's full width even
/// in a narrow split; a bar that hosts that toolbar shows it here instead.
struct BrowserPageCardAddressField: View {
    // MARK: - Static Variables

    /// The sidebar's own field, so the two match in height, corners and
    /// spacing, and follow the same corner setting.
    private static let metrics = BrowserSidebarAddressFieldMetrics.pointer

    // MARK: - Variables

    let page: BrowserPage?
    let tab: TabStateModel?
    let space: SpaceModel?
    let browser: BrowserStore
    let pages: BrowserPagePool
    /// Whether the window's palette lies over this field, which then hides
    /// under it until the palette closes.
    let isUnderPalette: Bool
    /// Where the field reports its frame for the palette to drop out of.
    let fieldFrames: BrowserPageBarFieldFrames
    /// Whether the field wears the address field's own surface, or lies on
    /// the bar as plain text that the pointer highlights.
    var isDressed = true
    /// Whether a developer page's toolbar takes the address's place here.
    var hostsDeveloperToolbar = false
    let activate: () -> Void

    /// Whether the field is wide enough to show Copy URL beside Site Controls.
    @State private var hasRoomForCopyURLButton = true
    /// Whether the pointer is over the field, which brings Copy URL back in a
    /// field too narrow to keep it.
    @State private var isHovering = false
    /// This field's stamp on the frame it reports, so a field for the same
    /// tab arriving before this one leaves keeps its entry.
    @State private var frameOwner = UUID()
    /// Whether the pointer is over the plain field's address, which it then
    /// highlights.
    @State private var isHoveringAddress = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var showsDeveloperToolbar: Bool {
        Self.showsDeveloperToolbar(page: page, tab: tab, pages: pages)
    }

    var body: some View {
        controls
            .modifier(
                BrowserPageCardAddressFieldDress(
                    isDressed: isDressed, page: page, branding: space?.settings.look,
                    activate: showsDeveloperToolbar ? nil : activate)
            )
            // Fades as the palette's surface grows out of it, and back as the
            // palette shrinks into it, at the sidebar field's pace.
            .animation(
                isUnderPalette ? BrowserCommandSurfaceMorph.leadingFade : BrowserCommandSurfaceMorph.trailingFade
            ) {
                $0.opacity(isUnderPalette ? 0 : 1)
            }
            .allowsHitTesting(!isUnderPalette)
            .onGeometryChange(for: Bool.self) {
                $0.size.width >= BrowserSidebarAddressFieldMetrics.copyURLButtonMinimumWidth
            } action: { hasRoom in
                if hasRoomForCopyURLButton != hasRoom {
                    hasRoomForCopyURLButton = hasRoom
                }
            }
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { frame in
                if let tabID = tab?.id { fieldFrames.register(frame, for: tabID, owner: frameOwner) }
            }
            .onDisappear {
                if let tabID = tab?.id { fieldFrames.removeFrame(for: tabID, owner: frameOwner) }
            }
            .onHover { hovering in
                withAnimation(CrestMotion.controlState.unlessReducingMotion(reduceMotion)) { isHovering = hovering }
            }
    }

    // MARK: - Actions - Drawing

    private var controls: some View {
        HStack(spacing: Self.metrics.contentSpacing) {
            leadingControl
            if showsDeveloperToolbar, hostsDeveloperToolbar, let page {
                BrowserDeveloperToolbar(
                    page: page, browser: browser, pages: pages, permissionCenter: pages.permissionCenter,
                    placement: .compactCardBar
                )
                .id(ObjectIdentifier(page))
            } else if showsDeveloperToolbar {
                Spacer(minLength: 0)
            } else if isDressed {
                addressContent
            } else {
                linkedAddress
            }
            HStack(spacing: Self.metrics.accessorySpacing) {
                if let page, page.credentialHeldSaveCandidate != nil {
                    BrowserAddressSavePasswordButton(page: page)
                }
                if let copyURLPage {
                    BrowserAddressCopyURLButton(page: copyURLPage)
                }
                if isDressed, let page {
                    BrowserReloadControl(
                        isLoading: page.live.isLoading,
                        isDeveloperMode: page.isDeveloperModeEnabled,
                        reloadOrStop: { page.performReload(.standard) },
                        reload: { page.performReload(.standard) },
                        reloadFromOrigin: { page.performReload(.fromOrigin) },
                        clearCookiesAndReload: { await page.clearSiteData(.siteData) },
                        reloadControlSize: BrowserPageBarMetrics.reloadControlSize,
                        menuControlSize: BrowserPageBarMetrics.reloadMenuControlSize
                    )
                }
                if isDressed, let siteControl = Self.siteControl(page: page, tab: tab, space: space) {
                    BrowserSiteControlButton(configuration: siteControl)
                }
            }
        }
    }

    private var addressContent: some View {
        BrowserAddressContent(
            text: .constant(address),
            isEditing: .constant(false),
            displayAddress: page?.live.displayAddress ?? tab?.displayAddress,
            activate: activate,
            editorAccessibilityLabel: "Page address",
            editorAccessibilityIdentifier: "page-card-address",
            summaryAccessibilityIdentifier: "page-card-address-display",
            display: BrowserDeviceAppearanceStore.shared.address.display,
            submit: {}
        )
    }

    /// The plain field's address as a piece as wide as the address, with Copy
    /// Link just before it, the two centered together in the field. The
    /// address takes the rest of the field's width only once it needs it. A
    /// click on it opens the palette, and the field's empty parts around the
    /// two move the window.
    private var linkedAddress: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                copyLinkButton
                addressPiece(addressContent.fixedSize(horizontal: true, vertical: false))
            }
            HStack(spacing: 0) {
                copyLinkButton
                addressPiece(addressContent)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The address on its own highlight, taking its own clicks under the
    /// window's title bar.
    private func addressPiece(_ content: some View) -> some View {
        content
            .padding(.horizontal, Self.metrics.horizontalPadding)
            .frame(height: BrowserPageBarMetrics.compactCard.fieldHeight)
            .background {
                Color.clear
                    .crestInteractiveSurface(isSelected: false, isHovering: isHoveringAddress)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: activate)
                    .accessibilityHidden(true)
            }
            .background {
                BrowserWindowTitleBarControlArea()
                    .accessibilityHidden(true)
            }
            .onHover { hovering in
                withAnimation(CrestMotion.controlState.unlessReducingMotion(reduceMotion)) {
                    isHoveringAddress = hovering
                }
            }
    }

    /// Copies the page's link as the developer toolbar's Copy Link does,
    /// once the page has an address to copy.
    @ViewBuilder
    private var copyLinkButton: some View {
        if let page, page.live.documentURL != nil {
            Button("Copy Link", systemImage: "link", action: page.copyDeveloperPageLink)
                .labelStyle(.iconOnly)
                .buttonStyle(
                    CrestChromeButtonStyle(
                        controlSize: CGSize(width: 28, height: BrowserPageBarMetrics.compactCard.fieldHeight))
                )
                .foregroundStyle(.secondary)
                .help("Copy Link")
                .accessibilityIdentifier("page-card-copy-link")
        }
    }

    /// The certificate button for a live site, else the lock or the search
    /// glyph in its place.
    @ViewBuilder
    private var leadingControl: some View {
        if let page, page.live.displayURL != nil {
            BrowserAddressSecurityButton(page: page, isSecure: isSecure)
        } else {
            BrowserSidebarAddressPlaceholderGlyph(isSecure: isSecure, metrics: Self.metrics)
        }
    }

    /// The page's address, or the tab's while it has no page.
    private var address: String {
        page?.live.displayURL?.absoluteString ?? tab?.url ?? ""
    }

    private var isSecure: Bool {
        PageSecurity.isSecure(page: page?.live, storedAddress: tab?.url)
    }

    /// The page the Copy URL button copies, while the person turned the
    /// button on, the field has room for it or the pointer is over it, and
    /// the page has an address to copy.
    private var copyURLPage: BrowserPage? {
        guard isDressed, BrowserDeviceAppearanceStore.shared.address.showsCopyURLButton,
            isHovering || hasRoomForCopyURLButton,
            let page, page.live.documentURL != nil
        else { return nil }
        return page
    }

    /// The page's Site Controls: its site settings, permission requests and
    /// extensions. A request on this card's page opens them here, on this
    /// card, whether or not it has focus.
    /// Whether the card shows a developer page's toolbar, which a page the
    /// card only mirrors leaves to the card that owns it.
    static func showsDeveloperToolbar(page: BrowserPage?, tab: TabStateModel?, pages: BrowserPagePool) -> Bool {
        guard let tab, !pages.isMirroringPage(for: tab.id) else { return false }
        return page?.isDeveloperModeEnabled == true
    }

    static func siteControl(page: BrowserPage?, tab: TabStateModel?, space: SpaceModel?)
        -> BrowserSiteControlConfiguration?
    {
        guard let page, page.live.displayURL != nil, let space else { return nil }
        return BrowserSiteControlConfiguration(
            page: page, space: space, selectedTabID: tab?.id,
            presentationChanged: { _ in }, contextMenuPresentationChanged: { _ in })
    }
}

/// What the card's field lies on: the address field's own surface, with the
/// tint that fills as the page loads, where a click that nothing inside the
/// field takes opens the palette; or, undressed, nothing, leaving its address
/// to take its own clicks.
private struct BrowserPageCardAddressFieldDress: ViewModifier {
    // MARK: - Static Variables

    private static let metrics = BrowserSidebarAddressFieldMetrics.pointer

    // MARK: - Variables

    let isDressed: Bool
    let page: BrowserPage?
    let branding: SpaceBranding?
    /// What a click on the dressed field does, or nil while a developer page
    /// keeps the address in its own toolbar.
    let activate: (() -> Void)?

    // MARK: - Actions - Drawing

    @ViewBuilder
    func body(content: Content) -> some View {
        if isDressed {
            content.browserAddressFieldSurface(
                metrics: Self.metrics,
                progress: 0,
                progressProvider: { [page] in page?.estimatedProgress ?? 0 },
                isLoading: page?.live.isLoading == true,
                isEditing: false,
                branding: branding,
                activate: activate
            )
        } else {
            content.frame(height: BrowserPageBarMetrics.compactCard.fieldHeight)
        }
    }
}
