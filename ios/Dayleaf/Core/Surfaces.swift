import SwiftUI

extension Animation {
    /// Things that move from one place to another.
    static let glide = Animation.spring(response: 0.38, dampingFraction: 0.84)
    /// Small changes of state.
    static let quick = Animation.spring(response: 0.26, dampingFraction: 0.9)
}

extension View {
    /// Raised above the paper: a bar, a panel or a menu that floats.
    func floating(_ theme: Theme, _ leaf: Leaf) -> some View {
        modifier(GlassSurfaceModifier(theme: theme, cornerRadius: leaf.radius))
    }

    @ViewBuilder
    func captureGlass(in namespace: Namespace.ID) -> some View {
        if #available(iOS 26.0, *) {
            glassEffectID("capture", in: namespace)
        } else {
            self
        }
    }

    /// A large panel of glass. It holds still under the finger.
    func glassPanel(_ theme: Theme, radius: CGFloat) -> some View {
        modifier(GlassSurfaceModifier(theme: theme, cornerRadius: radius, interactive: false))
    }

    /// Paper surface with a soft, clearly visible shadow (note cards, folders).
    func paperShadow(_ theme: Theme) -> some View {
        shadow(color: .black.opacity(theme.dark ? 0.40 : 0.05), radius: 1.5, y: 1)
            .shadow(color: .black.opacity(theme.dark ? 0.50 : 0.08), radius: 12, y: 8)
    }

    /// Flat paper background with optional dark-mode hairline edge.
    func flatPaper(_ theme: Theme, radius: CGFloat = 14) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(theme.paper, in: shape)
            .overlay {
                if theme.dark {
                    shape.strokeBorder(.white.opacity(0.08), lineWidth: 1)
                }
            }
    }

    /// Real Liquid Glass on iOS 26+, `.ultraThinMaterial` fallback on iOS 17-18, solid if Reduce Transparency is on.
    func glassCapsule(_ theme: Theme, interactive: Bool = true) -> some View {
        modifier(GlassCapsuleModifier(theme: theme, interactive: interactive))
    }

    // MARK: Zoom

    /// Where a screen opened with `zooms(from:in:)` grows out of. It can only have four equal corners.
    @ViewBuilder
    func zoomSource(_ id: String, in namespace: Namespace.ID?) -> some View {
        if #available(iOS 18.0, *), let namespace {
            matchedTransitionSource(id: id, in: namespace) { $0.clipShape(.rect(cornerRadius: Leaf.card.small)) }
        } else {
            self
        }
    }

    @ViewBuilder
    func zooms(from id: String?, in namespace: Namespace.ID?) -> some View {
        if #available(iOS 18.0, *), let id, let namespace {
            navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }
}

extension View {
    /// A row that scrolls sideways inside of something fades out at its two ends.
    func fadesAtEdges(_ width: CGFloat = 12) -> some View {
        mask {
            HStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: width)
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: width)
            }
        }
    }

    /// Content fades out softly under the bar at the top. Set on every view that scrolls up and
    /// down, because `.automatic` may stand for the hard edge in a later iOS.
    @ViewBuilder func softTopEdge() -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectStyle(.soft, for: .top).overlay { TopFade() }
        } else {
            self
        }
    }
}

/// Helps the soft edge of the system, which leaves what scrolls readable behind the clock and the title.
struct TopFade: View {
    /// Height of the bar with the buttons.
    private static let bar: CGFloat = 54
    @Environment(\.theme) private var theme

    var body: some View {
        if #available(iOS 26.0, *) {
            GeometryReader { geometry in
                let color = theme.editorBg.color
                LinearGradient(
                    stops: [
                        .init(color: color, location: 0), .init(color: color.opacity(0.9), location: 0.55),
                        .init(color: color.opacity(0), location: 1),
                    ], startPoint: .top, endPoint: .bottom
                )
                // A large title stands below the bar, and stays clear.
                .frame(height: min(geometry.safeAreaInsets.top, (UIWindow.current?.safeAreaInsets.top ?? 0) + Self.bar))
                .offset(y: -geometry.safeAreaInsets.top)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

private struct GlassSurfaceModifier: ViewModifier {
    let theme: Theme
    let cornerRadius: CGFloat
    var interactive = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if reduceTransparency {
            content.background(theme.paper, in: shape)
                .overlay { shape.strokeBorder(theme.glassEdge, lineWidth: 1) }
                .shadow(color: .black.opacity(theme.dark ? 0.45 : 0.09), radius: 14, y: 8)
        } else if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(interactive), in: shape)
        } else {
            content.background(.ultraThinMaterial, in: shape)
                .overlay { shape.strokeBorder(theme.glassEdge, lineWidth: 1) }
                .shadow(color: .black.opacity(theme.dark ? 0.45 : 0.09), radius: 14, y: 8)
        }
    }
}

private struct GlassCapsuleModifier: ViewModifier {
    let theme: Theme
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(theme.paper, in: .capsule)
                .overlay { Capsule().strokeBorder(theme.glassEdge, lineWidth: 1) }
                .shadow(color: .black.opacity(theme.dark ? 0.45 : 0.09), radius: 14, y: 8)
        } else if #available(iOS 26.0, *) {
            if interactive {
                content.glassEffect(.regular.interactive(), in: .capsule)
            } else {
                content.glassEffect(.regular, in: .capsule)
            }
        } else {
            content.background(.ultraThinMaterial, in: .capsule)
                .overlay { Capsule().strokeBorder(theme.glassEdge, lineWidth: 1) }
                .shadow(color: .black.opacity(theme.dark ? 0.45 : 0.09), radius: 14, y: 8)
        }
    }
}
