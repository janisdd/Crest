import SwiftUI

/// The device's surface material, striped so the bar reads as a developer tool.
struct BrowserDeveloperToolbarBackground: View {
    let isOpaque: Bool

    var body: some View {
        BrowserDeveloperToolbarStripes(isOpaque: isOpaque)
            .background { CrestSurfaceLayer(shape: Rectangle()) }
    }
}

/// The developer toolbar's diagonal stripes alone, for any bar that carries
/// the toolbar to lay over its own ground.
struct BrowserDeveloperToolbarStripes: View {
    // MARK: - Static Variables

    /// How strongly the stripes lighten a dark bar: fainter over an opaque
    /// bar, where nothing behind it softens them.
    private static let opaqueStripeOpacity = 0.025
    private static let stripeOpacity = 0.045
    /// How strongly the stripes darken a light bar, where lightening them
    /// would barely show.
    private static let opaqueLightStripeOpacity = 0.0055
    private static let lightStripeOpacity = 0.0075

    // MARK: - Variables

    let isOpaque: Bool

    @Environment(\.colorScheme) private var colorScheme

    /// The stripes' color: lighter than a dark bar, darker than a light one.
    private var stripeColor: Color {
        guard colorScheme == .light else {
            return .white.opacity(isOpaque ? Self.opaqueStripeOpacity : Self.stripeOpacity)
        }
        return .black.opacity(isOpaque ? Self.opaqueLightStripeOpacity : Self.lightStripeOpacity)
    }

    // MARK: - Actions - Drawing

    var body: some View {
        let color = stripeColor
        Canvas { context, size in
            drawStripes(in: &context, size: size, color: color)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func drawStripes(in context: inout GraphicsContext, size: CGSize, color: Color) {
        for x in stride(from: -size.height, through: size.width, by: 22) {
            var stripe = Path()
            stripe.move(to: CGPoint(x: x, y: 0))
            stripe.addLine(to: CGPoint(x: x + size.height, y: size.height))
            context.stroke(
                stripe,
                with: .color(color),
                lineWidth: 8
            )
        }
    }
}

struct BrowserDeveloperToolbarButton: View {
    let label: LocalizedStringKey
    let systemImage: String
    var isActive = false
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(CrestTypography.compactControlGlyph)
                .foregroundStyle(isActive ? .primary : .secondary)
        }
        .buttonStyle(BrowserDeveloperToolbarButtonStyle(isActive: isActive))
        .accessibilityLabel(Text(label))
        .help(Text(label))
    }
}

struct BrowserDeveloperToolbarDivider: View {
    @Environment(\.developerToolbarPlacement) private var placement

    var body: some View {
        Divider()
            .frame(height: placement.dividerHeight)
            .padding(.horizontal, BrowserDeveloperToolbarMetrics.dividerPadding)
            .accessibilityHidden(true)
    }
}

/// The bar's buttons: the design system's chrome surface, which shows a
/// tool that is on as selected, with the bar's own press motion.
private struct BrowserDeveloperToolbarButtonStyle: ButtonStyle {
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.developerToolbarPlacement) private var placement

    func makeBody(configuration: Configuration) -> some View {
        CrestChromeButtonStyle(
            controlSize: CGSize(width: placement.buttonSize, height: placement.buttonSize),
            isSelected: isActive
        )
        .makeBody(configuration: configuration)
        .scaleEffect(configuration.isPressed ? 0.94 : 1)
        .animation(
            CrestMotion.developerPress.unlessReducingMotion(reduceMotion),
            value: configuration.isPressed
        )
    }
}

enum BrowserDeveloperToolbarMetrics {
    static let itemSpacing: Double = 5
    static let dividerPadding: Double = 2
}
