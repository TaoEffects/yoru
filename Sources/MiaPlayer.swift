import SwiftUI

enum MiaMotion {
    static let focus = Animation.spring(response: 0.32, dampingFraction: 0.79, blendDuration: 0.10)
    static let glide = Animation.timingCurve(0.20, 0.82, 0.19, 1, duration: 0.42)
    static let fade = Animation.timingCurve(0.35, 0, 0.55, 1, duration: 0.19)
    static func reveal(from anchor: UnitPoint) -> AnyTransition {
        .asymmetric(insertion: .scale(scale: 0.955, anchor: anchor).combined(with: .opacity).animation(glide),
                    removal: .scale(scale: 0.985, anchor: anchor).combined(with: .opacity).animation(fade))
    }
    static func shelf(forward: Bool) -> AnyTransition {
        let shift: CGFloat = forward ? 25 : -25
        return .asymmetric(insertion: .offset(x: shift).combined(with: .opacity),
                           removal: .offset(x: -shift).combined(with: .opacity))
    }
}

// One material per floating group. No nested glass behind individual symbols.
struct MiaSurface: View {
    @Environment(\.yoruTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var solid
    @AppStorage("lightweight") private var lightweight = false
    var radius: CGFloat
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            if !solid && !lightweight { shape.fill(.ultraThinMaterial) }
            shape.fill(theme.background.opacity(solid || lightweight ? 1 : theme.night ? 0.55 : 0.69))
            shape.fill(LinearGradient(colors: [theme.bloom.opacity(0.13), .clear, theme.primary.opacity(0.035)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(theme.night ? 0.32 : 0.85),
                                                        theme.divider, theme.accent.opacity(0.28)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.9)
        }
        .shadow(color: .black.opacity(lightweight ? 0 : 0.15), radius: 11, y: 5)
        .allowsHitTesting(false)
    }
}

struct MiaGlyphStyle: PrimitiveButtonStyle {
    var selected = false
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        Button(configuration)
            .buttonStyle(MiaGlyphVisual(selected: selected, compact: compact))
            .directionalTarget(radius: 18, animatesButton: true, action: configuration.trigger)
    }
}

private struct MiaGlyphVisual: ButtonStyle {
    let selected: Bool
    let compact: Bool
    @Environment(\.yoruTheme) private var theme
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("lightweight") private var lightweight = false
    @AppStorage("animatePlaybackButtons") private var animated = true
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let active = hovered && enabled
        let moving = !reduced && !lightweight && animated
        let side: CGFloat = compact ? 31 : 37
        return configuration.label
            .font(.system(size: compact ? 14 : 16, weight: .medium))
            .foregroundStyle(selected ? theme.accent : theme.primary)
            .lineLimit(1).padding(.horizontal, compact ? 4 : 7)
            .frame(minWidth: side, minHeight: side)
            .background(Capsule().fill(selected ? theme.tint : theme.primary.opacity(active ? 0.09 : 0)))
            .contentShape(Capsule())
            .scaleEffect(moving ? (configuration.isPressed ? 0.90 : active ? 1.055 : 1) : 1)
            .opacity(enabled ? 1 : 0.30)
            .onHover { hovered = $0 }
            .animation(moving ? MiaMotion.focus : nil, value: active)
            .animation(moving ? MiaMotion.focus : nil, value: configuration.isPressed)
    }
}

struct MiaPlayDisc: View {
    let paused: Bool
    let compact: Bool
    let animate: Bool
    @Environment(\.yoruTheme) private var theme
    @State private var hovered = false
    var body: some View {
        let diameter: CGFloat = compact ? 40 : 49
        ZStack {
            Circle().fill(LinearGradient(colors: [theme.accent, theme.accent.opacity(0.84)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 0.8))
            // Both symbols occupy the same centre throughout the transition.
            ForEach([true,false],id: \.self) { play in
                Image(systemName: play ? "play.fill" : "pause.fill")
                    .font(.system(size: compact ? 16 : 19, weight: .bold))
                    .foregroundStyle(theme.background)
                    .offset(x: play ? 1 : 0)
                    .scaleEffect(play == paused || !animate ? 1 : 0.45)
                    .rotationEffect(.degrees(play == paused || !animate ? 0 : play ? -20 : 20))
                    .opacity(play == paused ? 1 : 0)
            }
        }
        .frame(width: diameter, height: diameter)
        .overlay(Circle().stroke(theme.accent.opacity(hovered ? 0.43 : 0.13), lineWidth: 1)
            .padding(hovered && animate ? -5 : -2))
        .scaleEffect(hovered && animate ? 1.045 : 1)
        .contentShape(Circle()).onHover { hovered = $0 }
        .animation(animate ? MiaMotion.focus : nil, value: paused)
        .animation(animate ? MiaMotion.focus : nil, value: hovered)
        .accessibilityHidden(true)
    }
}

struct MiaSignal: View {
    let playing: Bool
    @Environment(\.yoruTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("lightweight") private var lightweight = false
    @AppStorage("animatePlaybackButtons") private var animated = true
    var body: some View {
        let active = playing && !reduced && !lightweight && animated
        TimelineView(.animation(minimumInterval: 1.0/24, paused: !active)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    let phase = time * (4.1 + Double(i) * 0.78) + Double(i) * 1.62
                    Capsule().fill(theme.accent).frame(width: 2, height: active ? 8 + 4 * sin(phase) : [5,10,8,4][i])
                }
            }
        }.frame(width: 15, height: 14).accessibilityHidden(true)
    }
}

struct MiaControlsSurface: ViewModifier {
    let mia: Bool
    var playlist = false
    func body(content: Content) -> some View {
        if mia { content.background(MiaSurface(radius: playlist ? 24 : 29)) }
        else if playlist { content.modifier(Glass(radius: 27, tint: .black.opacity(0.46), fallback: panel)) }
        else { content.modifier(VideoGlass(radius: 28)) }
    }
}

struct MiaSubtitleSurface: ViewModifier {
    @Environment(\.yoruTheme) private var theme
    func body(content: Content) -> some View {
        if theme.isMia { content.foregroundStyle(theme.primary).background(MiaSurface(radius: 25)) }
        else { content.modifier(Glass(radius: 25, tint: .black.opacity(0.40), fallback: ink)) }
    }
}
