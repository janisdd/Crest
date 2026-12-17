import SwiftUI

extension EnvironmentValues {
    /// A bar above the page carries its toolbar: the main window's Top bar
    /// for a lone page, or the compact bar of the page's own card.
    @Entry var windowBarHostsDeveloperToolbar = false
    /// Where the developer toolbar around a control stands, which sizes it.
    @Entry var developerToolbarPlacement = BrowserDeveloperToolbarPlacement.page
}

/// Where the developer toolbar stands, and how it is drawn there: its own
/// striped strip along the top of the page, or in place of the address in a
/// bar above it, dressed as the address field or lying plain on the bar.
struct BrowserDeveloperToolbarPlacement: Equatable, Sendable {
    // MARK: - Static Variables

    /// Its own strip along the top of the page.
    static let page = BrowserDeveloperToolbarPlacement(
        buttonSize: 28, dividerHeight: 22, drawsStrip: true, wearsAddressField: false)
    /// The window's Top bar, in place of the address field.
    static let windowBar = BrowserDeveloperToolbarPlacement(
        buttonSize: 28, dividerHeight: 22, drawsStrip: false, wearsAddressField: true)
    /// A card's compact bar, in place of its plain address.
    static let compactCardBar = BrowserDeveloperToolbarPlacement(
        buttonSize: 24, dividerHeight: 16, drawsStrip: false, wearsAddressField: false)

    // MARK: - Variables

    let buttonSize: Double
    let dividerHeight: Double
    /// Whether the toolbar is a striped strip of its own.
    let drawsStrip: Bool
    /// Whether the toolbar wears the address field's surface in the bar.
    let wearsAddressField: Bool
}

struct BrowserDeveloperToolbar: View {
    // MARK: - Variables

    let page: BrowserPage
    let browser: BrowserStore
    let pages: BrowserPagePool
    let permissionCenter: BrowserSitePermissionCenter
    var placement = BrowserDeveloperToolbarPlacement.page

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var address = ""
    @State private var showsSiteSettings = false
    @State private var showsCaptureOptions = false
    @State private var isSiteSettingsPermissionsExpanded =
        BrowserSitePermissionDisclosure.defaultIsExpanded

    var body: some View {
        toolbar
            .environment(\.developerToolbarPlacement, placement)
            .onAppear(perform: synchronizeAddress)
            .onChange(of: page.live.displayURL) { _, _ in synchronizeAddress() }
    }

    // MARK: - Actions - Drawing

    @ViewBuilder
    private var toolbar: some View {
        if placement.drawsStrip {
            BrowserPageToolbarSurface(label: "Developer Toolbar", identifier: "developer-toolbar") {
                controls
            } background: {
                BrowserDeveloperToolbarBackground(isOpaque: reduceTransparency)
            }
        } else if placement.wearsAddressField {
            controls
                .browserAddressFieldSurface(
                    progress: 0,
                    progressProvider: { [page] in page.estimatedProgress },
                    isLoading: page.live.isLoading,
                    isEditing: false
                )
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Developer Toolbar")
                .accessibilityIdentifier("developer-toolbar")
        } else {
            controls
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Developer Toolbar")
                .accessibilityIdentifier("developer-toolbar")
        }
    }

    private var controls: some View {
        HStack(spacing: BrowserDeveloperToolbarMetrics.itemSpacing) {
            BrowserDeveloperViewportMenu(page: page)
            BrowserDeveloperToolbarDivider()
            BrowserDeveloperSiteSettingsControl(
                page: page,
                permissionCenter: permissionCenter,
                isPresented: $showsSiteSettings,
                permissionsExpansion: $isSiteSettingsPermissionsExpanded
            )
            BrowserDeveloperAddressField(address: $address, navigate: navigate)
            ViewThatFits(in: .horizontal) {
                actionControls.fixedSize(horizontal: true, vertical: false)
                overflowMenu
            }
        }
    }

    private var actionControls: some View {
        HStack(spacing: BrowserDeveloperToolbarMetrics.itemSpacing) {
            BrowserDeveloperToolbarButton(
                label: "Copy Link",
                systemImage: "link",
                action: page.copyDeveloperPageLink
            )
            BrowserDeveloperToolbarDivider()
            BrowserDeveloperCaptureControls(
                page: page,
                showsCaptureOptions: $showsCaptureOptions
            )
            BrowserDeveloperToolbarDivider()
            BrowserDeveloperInspectorControls(page: page)
        }
    }

    private var overflowMenu: some View {
        Menu {
            Group {
                Button("Copy Link", systemImage: "link", action: page.copyDeveloperPageLink)
                Menu("Capture Window", systemImage: "rectangle.inset.filled") {
                    Group {
                        Button("Capture in Portrait Mode", systemImage: "rectangle.portrait.on.rectangle.portrait") {
                            page.savePortraitCapture()
                        }
                        Button("Copy Full Page Capture", systemImage: "doc.on.clipboard") {
                            page.copyFullPageCapture()
                        }
                    }
                    .crestMenuActionLabelStyle()
                }
                .disabled(!page.pageEngine.registration.supports(.fullPageCapture))
                Button("Capture", systemImage: "camera", action: page.beginRegionCapture)
                    .disabled(!page.canCapture)
                Divider()
                Button("Toggle Console", systemImage: "apple.terminal") { page.toggleDeveloperPanel(.console) }
                Button("Toggle Network Panel", systemImage: "network") { page.toggleDeveloperPanel(.network) }
                Button("Inspect Element", systemImage: "scope") { page.toggleDeveloperPanel(.elements) }
            }
            .crestMenuActionLabelStyle()
        } label: {
            Image(systemName: "ellipsis")
                .frame(width: placement.buttonSize, height: placement.buttonSize)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Developer Tools")
        .accessibilityIdentifier("developer-tools-overflow")
        .help("Developer Tools")
    }

    // MARK: - Actions - Address

    private func synchronizeAddress() {
        address = page.live.displayURL?.absoluteString ?? ""
    }

    /// Loads what the person typed, which the core resolves by the Space's
    /// address rules.
    private func navigate() {
        let input = address
        if pages.activePage === page {
            browser.navigateSelectedTab(to: input)
            guard pages.navigate(to: input) else { return }
        } else {
            guard page.corePage.navigate(to: input) else { return }
        }
        synchronizeAddress()
    }
}
