import SwiftUI

// MARK: - Glass back button

/// The V4.5.6 back control — a circular Liquid Glass orb carrying the
/// Lucide `arrow-left` icon: a professionally drawn vector glyph (rounded
/// caps, 2.4 stroke) instead of a hand-built path. It looks identical in
/// every iOS version, mirrors correctly in RTL and matches the circular
/// glass header controls.
public struct GlassBackButton: View {
    var action: () -> Void
    var size: CGFloat = 34
    var inToolbar: Bool = false

    @Environment(\.layoutDirection) private var layoutDirection

    public init(size: CGFloat = 34, inToolbar: Bool = false, action: @escaping () -> Void) {
        self.size = size
        self.inToolbar = inToolbar
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            buttonLabel
        }
        .buttonStyle(PressableOrbStyle())
        .accessibilityLabel(Text(L("common.back", "Shared")))
    }

    @ViewBuilder
    private var buttonLabel: some View {
        let icon = AIcon(
            AstralIcons.back,
            size: size * 0.46,
            strokeWidth: 2.4,
            color: AstralTheme.textPrimary)
            // Mirror ONLY the arrow glyph in RTL so the glass lighting stays consistent.
            .scaleEffect(x: layoutDirection == .rightToLeft ? -1 : 1, y: 1)
            .frame(width: size, height: size)
            .contentShape(Circle())

        #if compiler(>=6.2)
        if #available(iOS 26.0, *), inToolbar {
            // iOS 26 navigation bars wrap ToolbarItem buttons in native Liquid Glass
            // automatically — drawing a second .liquidGlass orb inside creates double chrome.
            icon
        } else {
            icon.liquidGlass(in: Circle(), interactive: true)
        }
        #else
        icon.liquidGlass(in: Circle(), interactive: true)
        #endif
    }
}

// MARK: - Glass close button

/// The V4.5.6 close control — a circular Liquid Glass orb with the Lucide
/// `x` glyph. The Manus-style dismissal control for full-screen views
/// (the Astra Computer modal uses this instead of a back arrow).
public struct GlassCloseButton: View {
    var action: () -> Void
    var size: CGFloat = 34
    var inToolbar: Bool = false

    public init(size: CGFloat = 34, inToolbar: Bool = false, action: @escaping () -> Void) {
        self.size = size
        self.inToolbar = inToolbar
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            buttonLabel
        }
        .buttonStyle(PressableOrbStyle())
        .accessibilityLabel(Text(L("common.close", "Shared")))
    }

    @ViewBuilder
    private var buttonLabel: some View {
        let icon = AIcon(
            AstralIcons.close,
            size: size * 0.42,
            strokeWidth: 2.4,
            color: AstralTheme.textPrimary)
            .frame(width: size, height: size)
            .contentShape(Circle())

        #if compiler(>=6.2)
        if #available(iOS 26.0, *), inToolbar {
            icon
        } else {
            icon.liquidGlass(in: Circle(), interactive: true)
        }
        #else
        icon.liquidGlass(in: Circle(), interactive: true)
        #endif
    }
}

// MARK: - Press feedback

/// Scale-down press feedback that preserves the glass feel.
struct PressableOrbStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
