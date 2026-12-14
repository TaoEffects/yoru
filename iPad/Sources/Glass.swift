import SwiftUI

struct Lens: ViewModifier {
  let radius: CGFloat, tint: Color, blur: Bool
  @AppStorage("lightweight") var lightweight = false
  @AppStorage("showArtworkBlur") var glow = true
  @Environment(\.accessibilityReduceTransparency) var solid
  @Environment(\.colorScheme) var scheme
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
    let dark = scheme == .dark
    content.background {
      ZStack {
        if solid {
          shape.fill(dark ? Color(white: 0.11) : .white)
        } else if blur && glow && !lightweight {
          shape.fill(.ultraThinMaterial)
        }
        shape.fill(tint)
        shape.fill(
          LinearGradient(
            colors: [.white.opacity(dark ? 0.045 : 0.12), .clear], startPoint: .topLeading,
            endPoint: .bottomTrailing))
      }
    }.overlay(
      shape.strokeBorder(
        LinearGradient(
          stops: [
            .init(color: .white.opacity(blur ? 0.29 : 0.18), location: 0),
            .init(color: dark ? .white.opacity(0.08) : .black.opacity(0.06), location: 0.32),
            .init(color: dark ? .white.opacity(0.05) : .black.opacity(0.07), location: 0.77),
            .init(color: .white.opacity(0.20), location: 1),
          ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8
      ).allowsHitTesting(false))

  }
}
extension View {
  func lens(_ radius: CGFloat = 22, _ tint: Color = .white.opacity(0.08), blur: Bool = false)
    -> some View
  {
    modifier(Lens(radius: radius, tint: tint, blur: blur))
  }
}
struct SpringPress: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) var reduced
  @Environment(\.isEnabled) var enabled
  var small = false
  func makeBody(configuration: Configuration) -> some View {
    let active = configuration.isPressed && enabled && !reduced
    return configuration.label
      .brightness(active ? 0.04 : 0)
      .scaleEffect(x: active ? (small ? 0.935 : 0.975) : 1, y: active ? (small ? 0.935 : 0.975) : 1)
      .opacity(enabled ? 1 : 0.35)
      .animation(
        reduced
          ? nil
          : active
            ? .interactiveSpring(response: 0.17, dampingFraction: 0.82)
            : .spring(response: 0.36, dampingFraction: 0.77, blendDuration: 0.09), value: active)
  }
}

struct TabFrames: PreferenceKey {
  static var defaultValue: [Tab: CGRect] = [:]
  static func reduce(value: inout [Tab: CGRect], nextValue: () -> [Tab: CGRect]) {
    value.merge(nextValue(), uniquingKeysWith: { $1 })
  }
}
struct GlassTabs: View {
  @Binding var selected: Tab
  @AppStorage("lowercaseInterface") var lowercase = false
  let theme: YoruTheme
  let width: CGFloat
  let transfers: Int
  var cinema = false
  @Environment(\.accessibilityReduceMotion) var reduced
  @State var frames: [Tab: CGRect] = [:]
  @State var finger: CGFloat?
  @State var offset: CGFloat = 0
  var target: Tab {
    guard let finger else { return selected }
    return Tab.allCases.min {
      abs((frames[$0]?.midX ?? 0) - finger) < abs((frames[$1]?.midX ?? 0) - finger)
    } ?? selected
  }
  var body: some View {
    HStack(spacing: 2) {
      ForEach(Tab.allCases, id: \.self) { t in
        Button {
          selected = t
        } label: {
          HStack(spacing: 6) {
            Image(systemName: t.icon).scaleEffect(target == t && finger != nil ? 1.14 : 1)
            if width > 740 { Text(lowercase ? t.rawValue.lowercased() : t.rawValue).lineLimit(1) }
            if transfers > 0 && t == .downloads {
              Text("\(transfers)").foregroundColor(theme.accent)
            }
          }.font(bodyFont(width > 890 ? 16 : 14, true))
            .foregroundColor(theme.primary.opacity(t == target ? 1 : 0.76))
            .frame(minWidth: 42, minHeight: 44).padding(
              .horizontal, width > 890 ? 13 : width > 740 ? 7 : 0
            )
            .contentShape(Capsule())
        }.accessibilityLabel(t.rawValue)
          .accessibilityAddTraits(selected == t ? .isSelected : [])
          .background(
            GeometryReader { geo in
              Color.clear.preference(
                key: TabFrames.self, value: [t: geo.frame(in: .named("YoruTabs"))])
            })
      }
    }.buttonStyle(SpringPress()).padding(3).coordinateSpace(name: "YoruTabs")
      .onPreferenceChange(TabFrames.self) { frames = $0 }
      .background {
        if let frame = frames[target] {
          let active = finger != nil && !reduced
          let cx = frame.midX + (active ? offset : 0)
          Color.clear.frame(width: frame.width, height: 44)
            .lens(21, theme.accent.opacity(active ? 0.20 : 0.115))
            .scaleEffect(x: active ? 1.035 : 1, y: active ? 1.045 : 1)
            .position(x: cx, y: frame.midY)
            .animation(
              reduced
                ? nil
                : .spring(
                  response: active ? 0.23 : 0.39, dampingFraction: active ? 0.87 : 0.80,
                  blendDuration: 0.09), value: target
            )
            .animation(reduced ? nil : YoruMotion.selection, value: active)
        }
      }

      .simultaneousGesture(
        DragGesture(minimumDistance: 6, coordinateSpace: .named("YoruTabs"))
          .onChanged { v in
            finger = v.location.x
            if let frame = frames[target] {
              offset = max(-14, min(14, (v.location.x - frame.midX) * 0.34))
            }
          }.onEnded { _ in
            let choice = target
            withAnimation(reduced ? nil : YoruMotion.selection) {
              selected = choice
              finger = nil
              offset = 0
            }
          })
  }
}

struct YoruHeader: View {
  @Binding var selection: Tab
  let width: CGFloat
  let theme: YoruTheme
  let transfers: Int
  var cinema = false
  var settings: () -> Void
  var body: some View {
    ZStack {
      HStack(spacing: 6) {
        if width > 445 {
          Button {
            selection = .home
          } label: {
            HStack(spacing: 7) {
              Image(cinema || theme.colorScheme == .dark ? "YoruCatDark" : "YoruCatLight")
                .renderingMode(.original).resizable().scaledToFit()
                .frame(width: width > 890 ? 30 : 25, height: width > 890 ? 30 : 25)
                .accessibilityHidden(true)
              Text("Yoru").font(.custom("InstrumentSerif-Italic", size: 31)).offset(y: -1)
            }.frame(height: 44)
          }
        }
        Spacer()
        Button(action: settings) {
          Image(systemName: "gearshape").frame(width: 44, height: 44).lens(
            22, cinema ? .white.opacity(0.065) : theme.tint)
        }
        .accessibilityLabel("Réglages")
      }
      GlassTabs(
        selected: $selection, theme: theme, width: width, transfers: transfers, cinema: cinema
      )
      .padding(.horizontal, width > 740 ? (width > 890 ? 102 : 90) : 50)
    }.padding(.horizontal, width > 550 ? 16 : 9).frame(maxWidth: .infinity).frame(height: 50)
      .lens(
        25, cinema ? Color(white: 0.075).opacity(0.87) : theme.card.opacity(0.68), blur: !cinema
      )
      .padding(.horizontal, 13).padding(.vertical, cinema ? 2 : 8)
      .foregroundColor(theme.primary).buttonStyle(SpringPress())
  }
}
