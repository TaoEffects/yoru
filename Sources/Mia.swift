import SwiftUI
import CoreText

extension Color {
    init(paper hex: Int) {
        self.init(.sRGB, red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

enum MiaPalette: String, CaseIterable {
    case iris = "Violette", sage = "Sauge", amber = "Ambre"
    func theme(_ dark: Bool) -> YoruTheme {
        switch self {
        case .iris: return dark ? .miaNight : .miaDay
        case .sage: return dark ? .sageNight : .sageDay
        case .amber: return dark ? .amberNight : .amberDay
        }
    }
}

struct MiaPreferences: DynamicProperty {
    @AppStorage("miaSkin") var enabled = false
    @AppStorage("miaAppearance") var appearance = "system"
    @AppStorage("miaPalette") var palette = MiaPalette.iris
    @AppStorage("theme") var classic = InterfaceDefaults.theme
    @Environment(\.colorScheme) var scheme
    var theme: YoruTheme {
        enabled ? palette.theme(appearance == "system" ? scheme == .dark : appearance == "dark") : classic
    }
}

enum MiaType {
    private static let registered: Void = {
        guard let url = Bundle.main.url(forResource: "Newsreader", withExtension: "ttf", subdirectory: "Fonts") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()
    static func serif(_ size: CGFloat) -> Font {
        _ = registered
        let base = NSFontManager.shared.font(withFamily: "Newsreader", traits: [], weight: 5, size: size)
            ?? NSFont(name: "Georgia", size: size) ?? .systemFont(ofSize: size)
        let descriptor = base.fontDescriptor.addingAttributes([.cascadeList: [NSFontDescriptor(name: "HiraMinProN-W3", size: size)]])
        return Font(NSFont(descriptor: descriptor, size: size) ?? base)
    }
}

extension YoruTheme {
    var isMia: Bool { !YoruTheme.classicThemes.contains(self) }
    static let classicThemes: [Self] = [.creme,.aurore,.nuit,.iris,.lagon,.framboise,.peche]
    func heading(_ size: CGFloat) -> Font { isMia ? MiaType.serif(size) : YoruTypography.display(size) }
    var night: Bool { colorScheme == .dark }
    var bloom: Color {
        switch self {
        case .sageDay, .sageNight: return Color(paper: 0x79B696)
        case .amberDay, .amberNight: return Color(paper: 0xF09C58)
        default: return Color(paper: 0x9161F4)
        }
    }
}

// One small repeating texture, shared by every window.
struct MiaPaper: View {
    @Environment(\.yoruTheme) var theme
    @AppStorage("lightweight") private var lightweight = false
    private static let grain: NSImage = {
        var seed: UInt64 = 47
        let pixels = (0..<16384).map { _ -> UInt8 in
            seed = seed &* 6364136223846793005 &+ 1
            return UInt8(seed >> 56)
        }
        let data = CGDataProvider(data: Data(pixels) as CFData)!
        let image = CGImage(width: 128, height: 128, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: 128,
                            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [], provider: data, decode: nil,
                            shouldInterpolate: false, intent: .defaultIntent)!
        return NSImage(cgImage: image, size: NSSize(width: 96, height: 96))
    }()
    var body: some View {
        ZStack {
            theme.background
            RadialGradient(colors: [theme.bloom.opacity(theme.night ? 0.26 : 0.21), .clear],
                           center: UnitPoint(x: 0.15, y: -0.02), startRadius: 0, endRadius: 570)
            RadialGradient(colors: [Color(paper: 0xDA8743).opacity(0.14), .clear],
                           center: .bottomTrailing, startRadius: 0, endRadius: 510)
            if !lightweight {
                Image(nsImage: Self.grain).resizable(resizingMode: .tile)
                    .blendMode(theme.night ? .screen : .multiply).opacity(theme.night ? 0.035 : 0.045)
            }
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct MiaSkinChooser: View {
    @Environment(\.yoruTheme) private var theme
    @Binding var enabled: Bool
    @Binding var appearance: String
    @Binding var palette: MiaPalette

    private func sample(_ mia: Bool) -> some View {
        let color = mia ? palette.theme(theme.night) : YoruTheme.framboise
        return Button { enabled = mia } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 10) {
                    if mia {
                        VStack(alignment: .leading, spacing: 4) {
                            Circle().fill(color.accent).frame(width: 7, height: 7)
                            ForEach(0..<3, id: \.self) { i in Capsule().fill(color.primary.opacity(0.45)).frame(width: i == 1 ? 17 : 24, height: 2) }
                        }.padding(7).background(color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
                    }
                    VStack(alignment: .leading, spacing: 7) {
                        if !mia { Capsule().fill(.white.opacity(0.18)).frame(height: 8) }
                        Text(mia ? "mia." : "Yoru").font(mia ? MiaType.serif(29) : YoruTypography.display(25, italic: true))
                        Capsule().fill(color.accent).frame(width: 36, height: 5)
                    }
                    Spacer()
                    YoruMark(dark: color.night).frame(width: 44, height: 44)
                }.foregroundStyle(color.primary).padding(13).frame(height: 90)
                    .background(LinearGradient(colors: [color.background, color.bloom.opacity(0.22)], startPoint: .bottomLeading, endPoint: .topTrailing).background(color.background))
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                    .overlay(RoundedRectangle(cornerRadius: 15).stroke(enabled == mia ? theme.accent : theme.divider, lineWidth: enabled == mia ? 2 : 1))
                HStack {
                    Text(mia ? "Mia" : "Yoru classique")
                    Spacer()
                    if enabled == mia { Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.accent) }
                }.padding(.horizontal, 4)
            }.contentShape(Rectangle())
        }.buttonStyle(DirectionalPlainStyle()).accessibilityAddTraits(enabled == mia ? .isSelected : [])
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) { sample(false); sample(true) }
            if enabled {
                Picker("Mode", selection: $appearance) {
                    Text("Système").tag("system")
                    Text("Clair").tag("light")
                    Text("Sombre").tag("dark")
                }.pickerStyle(.segmented)
                HStack(spacing: 14) {
                    ForEach(MiaPalette.allCases, id: \.self) { item in
                        Button { palette = item } label: {
                            HStack(spacing: 6) {
                                Circle().fill(item.theme(theme.night).bloom).frame(width: 15, height: 15)
                                Text(item.rawValue)
                            }.padding(.horizontal, 9).padding(.vertical, 7)
                                .background(palette == item ? theme.tint : .clear, in: Capsule())
                                .overlay(Capsule().stroke(palette == item ? theme.accent : .clear))
                        }.buttonStyle(DirectionalPlainStyle()).accessibilityAddTraits(palette == item ? .isSelected : [])
                    }
                    Spacer()
                }
            }
        }
    }
}

struct MiaRail: View {
    @ObservedObject var model: Model
    let tabs: [Model.Tab]
    let narrow: Bool
    let forced: Bool
    @Binding var collapsed: Bool
    @Environment(\.yoruLabels) private var labels
    @Environment(\.yoruTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @AppStorage("lightweight") private var lightweight = false
    @State private var hovered: String?
    private var playing: Bool { model.tab == .player }
    @Namespace private var selection
    private var animate: Animation? { reduceMotion || lightweight ? nil : .spring(response: 0.38, dampingFraction: 0.87) }
    private func row(_ title: String, _ symbol: String, active: Bool = false, badge: Int = 0, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .symbolVariant(active ? .fill : .none)
                    .font(.system(size: 16, weight: .medium)).frame(width: 23)
                    .foregroundStyle(active ? theme.accent : theme.primary.opacity(0.82))
                    .scaleEffect(hovered == title && animate != nil ? 1.10 : 1)
                    .overlay(alignment: .topTrailing) {
                        if narrow && badge > 0 { Circle().fill(theme.accent).frame(width: 6, height: 6).offset(x: 2,y: -2) }
                    }
                if !narrow {
                    Text(labels(title)).font(.system(size: 14, weight: active ? .semibold : .regular)).lineLimit(1)
                    Spacer(minLength: 0)
                    if badge > 0 { Text(String(badge)).font(.caption.monospacedDigit()).foregroundStyle(theme.accent) }
                }
            }.foregroundStyle(active ? theme.primary : theme.primary.opacity(0.81))
                .padding(.horizontal, narrow ? 0 : 11).frame(maxWidth: .infinity).frame(height: 39)
                .background {
                    if active {
                        Capsule().fill(theme.accent.opacity(theme.night ? 0.17 : 0.11))
                            .overlay(Capsule().strokeBorder(theme.divider.opacity(0.5)))
                            .matchedGeometryEffect(id: "tab", in: selection)
                    } else if hovered == title { Capsule().fill(theme.primary.opacity(0.05)) }
                }.contentShape(Capsule())
        }.buttonStyle(DirectionalPlainStyle(radius: 20, priority: active ? 1 : 0))
            .accessibilityLabel(title).accessibilityAddTraits(active ? .isSelected : []).help(title)
            .onHover { hovered = $0 ? title : nil }
            .overlay(alignment: .leading) {
                if narrow && hovered == title {
                    Text(labels(title)).font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.primary).fixedSize().padding(.horizontal, 12).padding(.vertical, 7)
                        .background(MiaSurface(radius: 18)).offset(x: 55)
                        .transition(animate == nil ? .identity : .opacity.combined(with: .offset(x: -5)))
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
    }
    private var recent: [Episode] {
        var seen = Set<String>()
        return model.series.compactMap { model.resumeEpisode(in: $0.episodes) }
            .sorted { model.progress($0).updated > model.progress($1).updated }
            .filter { seen.insert($0.showID).inserted }
    }
    var body: some View {
        VStack(spacing: playing ? 1 : 3) {
            if !playing {
            HStack(spacing: 7) {
                if !narrow || forced {
                    YoruMark(dark: theme.night).frame(width: 33, height: 33)
                }
                if !narrow {
                    Text("yoru.").font(MiaType.serif(30)).padding(.top, 5)
                    Spacer()
                }
                if !forced {
                    Button { withAnimation(animate) { collapsed.toggle() } } label: {
                        Image(systemName: "sidebar.left").font(.system(size: 15)).foregroundStyle(theme.mutedText).frame(width: 30, height: 34)
                    }.buttonStyle(DirectionalPlainStyle()).help(narrow ? "Déplier" : "Replier")
                }
            }.frame(height: 44).padding(.horizontal, narrow ? 0 : 8).padding(.bottom, 14)
            }
            ForEach(tabs, id: \.self) { tab in
                let transfers = tab == .downloads ? model.activeTransfers.count : 0
                row(tab.rawValue, tab == .home ? "house" : tab == .library ? "books.vertical" : tab == .player ? "play.rectangle" : "arrow.down.to.line",
                    active: model.tab == tab && !model.watchlistOpen, badge: transfers) {
                    model.presentedAnime = nil
                    model.watchlistOpen = false
                    if transfers > 0 && model.tab != .downloads { model.selectDownloadPane(.transfers) }
                    model.tab = tab
                }.keyboardShortcut(tab == .home ? "0" : tab == .library ? "1" : tab == .player ? "2" : "3")
            }
            if !playing && tabs.contains(.downloads) && model.state.nautiljonWatchlist?.isEmpty == false {
                row("À voir", "bookmark", active: model.watchlistOpen) {
                    model.presentedAnime = nil
                    model.watchlistOpen = true
                }
            }
            if !narrow && tabs.contains(.library) {
                let episodes = recent
                if !episodes.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(labels("En cours")).font(.system(size: 12, weight: .medium)).foregroundStyle(theme.mutedText).padding(.leading, 11)
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 5) {
                                ForEach(episodes.prefix(12)) { episode in
                                    Button { model.play(episode) } label: {
                                        HStack(spacing: 9) {
                                            AnimeCover(title: episode.title, id: model.state.shows[episode.showID]?.aniListID,
                                                       url: model.anime[episode.showID]?.coverImage?.large, width: 31, height: 41)
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(episode.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                                                Text(episode.display).font(.system(size: 11)).lineLimit(1).foregroundStyle(theme.mutedText)
                                            }
                                            Spacer(minLength: 0)
                                        }.padding(6).background(hovered == episode.id ? theme.tint : .clear, in: RoundedRectangle(cornerRadius: 11)).contentShape(Rectangle())
                                    }.buttonStyle(DirectionalPlainStyle()).onHover { hovered = $0 ? episode.id : nil }.help(episode.title)
                                }
                            }
                        }
                    }.padding(.top, 24)
                }
            }
            if !playing {
                Spacer(minLength: 0)
                row("Ouvrir une vidéo", "plus", action: model.chooseVideos)
            }
            Divider().padding(.horizontal, 9).padding(.vertical, 6)
            row("Réglages", "gearshape") { model.settings = true }
        }
        .padding(playing ? 6 : 9).frame(width: playing ? 53 : narrow ? 62 : 221)
        .foregroundStyle(theme.primary)
        .background {
            if playing { MiaSurface(radius: 26) } else {
            let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
            if !opaque && !lightweight {
                shape.fill(.ultraThinMaterial).opacity(0.4)
            }
            shape.fill(theme.card.opacity(opaque ? 1 : 0.43))
                .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(theme.night ? 0.24 : 0.85),theme.divider], startPoint: .topLeading, endPoint: .bottomTrailing)))
                .shadow(color: Color.black.opacity(0.055), radius: 14, y: 7)
            }
        }.animation(animate, value: model.tab)
            .animation(animate, value: hovered)
    }
}

// The fine arcs are drawn in points, independently of the size of the still.
private struct LunarArc: View {
    @Environment(\.yoruTheme) var theme
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let c = CGPoint(x: w * 0.62, y: h * 0.56)
            let radius = h * 0.48
            let ink = theme.primary
            for i in [0, 1] {
                var path = Path()
                path.addArc(center: c, radius: radius + CGFloat(i * 6),
                            startAngle: .degrees(i == 0 ? 111 : 170), endAngle: .degrees(i == 0 ? 284 : 230), clockwise: false)
                context.stroke(path, with: .linearGradient(Gradient(colors: [ink.opacity(0.10), ink.opacity(0.46), ink.opacity(0.05)]),
                               startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: h)), lineWidth: 0.7)
            }
            for (degrees, r) in [(220.0, 8.0), (229, 2.7), (150, 4.2), (125, 2.3), (246, 3.2)] {
                let x = c.x + radius * cos(degrees * .pi / 180)
                let y = c.y + radius * sin(degrees * .pi / 180)
                var star = Path()
                star.move(to: CGPoint(x: x, y: y-r))
                for (dx,dy) in [(r,0.0),(0.0,r),(-r,0.0),(0.0,-r)] {
                    star.addQuadCurve(to: CGPoint(x: x+dx, y: y+dy), control: CGPoint(x:x,y:y))
                }
                context.fill(star, with: .color(theme.night ? Color(paper: 0xFFE1B1) : theme.accent))
            }
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct MiaHome: View {
    @ObservedObject var model: Model
    let clearance: CGFloat
    let online: Bool
    @Environment(\.yoruTheme) private var theme
    @Environment(\.yoruLabels) private var labels
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.miniPlaybackClearance) private var mini
    @AppStorage("showRecommendations") private var recommend = true
    @AppStorage("hideEpisodeSpoilers") private var hidden = false
    @AppStorage("lightweight") private var lightweight = false
    @State private var page = 0
    @State private var resumeArt: Anime?
    @Namespace private var indicator

    private var entries: [Discovery] {
        guard online && recommend else { return [] }
        var seen = Set<Int>()
        return Array((model.nautiljonRecommendations + model.recommendations).filter { seen.insert($0.id).inserted }.prefix(5))
    }

    var body: some View {
        GeometryReader { geo in
            let inset: CGFloat = geo.size.width < 850 ? 23 : 38
            let width = max(1, min(1480, geo.size.width - 2 * inset))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 29) {
                    feature(width: width, height: min(460, max(340, geo.size.height * 0.49)))
                    if let offer = model.suggestedSeason, online {
                        SeasonOfferCard(offer: offer, model: model, opensProfile: true)
                    }
                    if recommend && online {
                        if !model.nautiljonRecommendations.isEmpty {
                            MiaShelf(model: model, items: model.nautiljonRecommendations, width: width,
                                     heading: "À voir", watchlist: true)
                        }
                        if !model.recommendations.isEmpty {
                            MiaShelf(model: model, items: model.recommendations, width: width,
                                     heading: model.recommendations.contains { $0.reason != nil } ? "Pour toi" : "À découvrir")
                        } else if model.recommending {
                            ProgressView().controlSize(.small)
                        } else {
                            Button(labels("Afficher des suggestions")) { Task { await model.discover() } }.buttonStyle(ControlStyle())
                        }
                    }
                    if !model.series.isEmpty {
                        HomeView(model: model, navigationClearance: 0).libraryShelf
                    }
                }.frame(width: max(1, width)).padding(.top, clearance + 5).padding(.bottom, mini + 36)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func feature(width: CGFloat, height: CGFloat) -> some View {
        let resume = model.continuing
        let picks = entries
        let count = picks.count + (resume == nil ? 0 : 1)
        let index = page < count ? page : 0
        let item = index == 0 ? resume : nil
        let offset = index - (resume == nil ? 0 : 1)
        let pick = picks.indices.contains(offset) ? picks[offset] : nil
        let anime = item.flatMap { model.anime[$0.showID] ?? resumeArt } ?? pick?.entry
        let title = item?.title ?? anime?.title.english ?? anime?.name ?? "Yoru"
        let progress = item.map(model.progress)
        let show = !hidden || progress?.watched == true
        let small = width < 820
        return ZStack(alignment: .leading) {
            ZStack {
                RadialGradient(colors: [theme.bloom.opacity(0.33),.clear], center: .center, startRadius: 8, endRadius: height * 0.63)
                YoruMark(dark: theme.night).frame(width: height * 0.4, height: height * 0.4)
                WideArtwork(url: anime?.bannerImage ?? anime?.coverImage?.large, episode: show ? item : nil, seconds: progress?.seconds)
                    .id(title + String(show)).transition(reduced || lightweight ? .identity : .opacity.combined(with: .scale(scale: 1.027)))
            }
            .frame(width: width * 0.70, height: height)
            .mask {
                LinearGradient(stops: [.init(color:.clear, location:0),.init(color:.black.opacity(0.18), location:0.19),
                                       .init(color:.black, location:0.52), .init(color:.black, location:0.93),.init(color:.clear, location:1)],
                               startPoint: .leading, endPoint: .trailing)
                .mask(LinearGradient(stops: [.init(color:.clear, location:0), .init(color:.black, location:0.22),
                                             .init(color:.black, location:0.77), .init(color:.clear, location:1)],
                                     startPoint: .top, endPoint: .bottom))
            }
            .frame(width: width, alignment: .trailing)
            LunarArc().frame(width: width * 0.64, height: height * 0.94).frame(width: width, alignment: .trailing)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: item != nil ? "moon.stars.fill" : "sparkles")
                    Text(labels(item != nil ? "En cours" : pick != nil ? "À découvrir" : "Bibliothèque")).tracking(0.5)
                }.font(.system(size: 13, weight: .medium)).foregroundStyle(theme.accent)
                Text(title).font(MiaType.serif(min(70, max(43, width * 0.060))))
                    .lineLimit(3).minimumScaleFactor(0.5).allowsTightening(true)
                    .frame(maxHeight: height * 0.405, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(title).accessibilityAddTraits(.isHeader)
                if let native = anime?.title.native, native != title, !native.isEmpty {
                    Text(native).font(MiaType.serif(small ? 14 : 16)).foregroundStyle(theme.mutedText)
                        .lineLimit(1).minimumScaleFactor(0.74).help(native)
                }
                if let item, let progress {
                    HStack(spacing: 9) {
                        if item.number != nil { Text(labels(item.display)) }
                        if progress.duration > 0 {
                            Circle().fill(theme.mutedText).frame(width: 3, height: 3)
                            Text(formatTime(progress.seconds) + " / " + formatTime(progress.duration)).monospacedDigit()
                        }
                    }.font(.system(size: small ? 12 : 14)).foregroundStyle(theme.mutedText).lineLimit(1).minimumScaleFactor(0.8)
                    ProgressLine(fraction: progress.fraction, tint: theme.accent, track: theme.primary.opacity(0.13))
                        .frame(maxWidth: min(300, width * 0.36))
                }
                HStack(spacing: 11) {
                    Button {
                        if let item { model.play(item) }
                        else if let pick { model.present(pick) }
                        else { model.chooseVideos() }
                    } label: {
                        HStack(spacing: 9) {
                            Image(systemName: item != nil ? "play.fill" : pick != nil ? "arrow.up.right" : "folder")
                            Text(labels(item != nil ? "Reprendre" : pick != nil ? "Voir la fiche" : "Ouvrir une vidéo"))
                        }.font(.system(size: 15, weight: .semibold)).padding(.horizontal, 22).frame(height: 44)
                            .foregroundStyle(theme.background).background(theme.accent, in: Capsule())
                            .shadow(color: theme.accent.opacity(0.17), radius: 11, y: 4)
                            .contentShape(Capsule())
                    }.buttonStyle(DirectionalPlainStyle(radius: 22))
                    if let item {
                        Button { model.select(item.showID); model.tab = .library } label: {
                            Image(systemName: "list.bullet").frame(width: 44, height: 44)
                                .background(theme.primary.opacity(0.06), in: Circle()).overlay(Circle().stroke(theme.divider))
                        }.buttonStyle(DirectionalPlainStyle(radius: 22)).help("Voir les épisodes").accessibilityLabel("Voir les épisodes")
                    }
                }.padding(.top, 6)
            }.frame(width: width * (small ? 0.48 : 0.45), alignment: .leading)
                .id(title).transition(.opacity)
        }
        .frame(width: width, height: height)
        .overlay(alignment: .bottomTrailing) {
            if count > 1 {
                HStack(spacing: 4) {
                    ForEach(0..<count, id: \.self) { i in
                        Button { page = i } label: {
                            Capsule().fill(theme.primary.opacity(0.26))
                                .frame(width: index == i ? 22 : 6, height: 6)
                                .overlay {
                                    if index == i {
                                        Capsule().fill(theme.accent).matchedGeometryEffect(id: "page", in: indicator)
                                    }
                                }
                                .padding(.horizontal, 3).frame(height: 29).contentShape(Rectangle())
                        }.buttonStyle(DirectionalPlainStyle()).accessibilityLabel("Sélection \(i+1)")
                    }
                }.padding(.horizontal, 12).background(theme.card.opacity(0.82), in: Capsule()).padding(14)
            }
        }
        .animation(reduced || lightweight ? nil : MiaMotion.glide, value: index)
        .task(id: resume?.id) {
            resumeArt = nil
            guard let resume, model.anime[resume.showID] == nil else { return }
            let pref = model.state.shows[resume.showID]
            let art = await ArtworkCatalog.shared.match(pref?.query.nonEmpty ?? resume.title, id: pref?.aniListID)
            if !Task.isCancelled { resumeArt = art }
        }
    }
}

private struct MiaShelf: View {
    @ObservedObject var model: Model
    let items: [Discovery]
    let width: CGFloat
    let heading: String
    var watchlist = false
    @State private var page = 0
    @State private var forward = true
    @State private var hovered: Int?
    @Environment(\.yoruLabels) private var labels
    @Environment(\.yoruTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("lightweight") private var lightweight = false

    var body: some View {
        let count = max(3, Int(ceil((width + 17) / 187)))
        let last = max(0, (items.count - 1) / count)
        let current = min(page, last)
        let card = max(1, (width - CGFloat(count - 1) * 17) / CGFloat(count))
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 13) {
                Text(labels(heading)).font(MiaType.serif(34)).accessibilityAddTraits(.isHeader)
                Rectangle().fill(theme.divider).frame(height: 1)
                if watchlist {
                    Button { model.watchlistOpen = true } label: {
                        Text(labels("Voir tout")).font(.system(size: 13, weight: .medium)).foregroundStyle(theme.accent)
                    }.buttonStyle(DirectionalPlainStyle())
                }
                if last > 0 {
                    HStack(spacing: 0) {
                        ForEach([-1,1],id: \.self) { step in
                            Button { forward = step > 0; page = current + step } label: {
                                Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
                                    .font(.system(size: 12,weight:.semibold)).frame(width: 32, height: 30)
                                    .opacity((step < 0 ? current == 0 : current == last) ? 0.32 : 1)
                            }.buttonStyle(DirectionalPlainStyle()).disabled(step < 0 ? current == 0 : current == last)
                                .accessibilityLabel(step < 0 ? "Précédent" : "Suivant")
                        }
                    }.background(theme.primary.opacity(0.06), in: Capsule()).overlay(Capsule().stroke(theme.divider))
                }
            }
            HStack(alignment: .top, spacing: 17) {
                ForEach(items.dropFirst(current * count).prefix(count)) { pick in
                    let name = pick.entry.title.english ?? pick.entry.name
                    Button { model.present(pick) } label: {
                        VStack(alignment: .leading, spacing: 11) {
                            ZStack {
                                theme.card
                                YoruMark(dark: theme.night).frame(width: 34,height: 34)
                                WideArtwork(url: pick.entry.coverImage?.large)
                                    .scaleEffect(hovered == pick.id && !reduced && !lightweight ? 1.046 : 1)
                                    .animation(reduced || lightweight ? nil : MiaMotion.glide, value: hovered == pick.id)
                            }.frame(width: card, height: card * 1.39)
                                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 15,style:.continuous).strokeBorder(theme.divider))
                                .shadow(color: .black.opacity(hovered == pick.id ? 0.23 : 0.12), radius: hovered == pick.id ? 13 : 6, y: 5)
                            Text(name).font(.system(size: 14, weight: .medium)).lineLimit(2).multilineTextAlignment(.leading)
                        }.frame(width: card, alignment: .leading)
                            .offset(y: hovered == pick.id && !reduced && !lightweight ? -5 : 0)
                            .contentShape(Rectangle())
                    }.buttonStyle(DirectionalPlainStyle()).help(name)
                        .onHover { hovered = $0 ? pick.id : nil }
                        .contextMenu {
                            Button(labels("Choisir une version")) { model.findRecommendation(pick) }
                            Button(labels("Ajouter à regarder")) { model.plan(pick.entry.name, catalogID: pick.entry.id) }
                        }
                }
            }.id(current).transition(reduced || lightweight ? .identity : MiaMotion.shelf(forward: forward))
        }.animation(reduced || lightweight ? nil : MiaMotion.focus, value: hovered)
            .animation(reduced || lightweight ? nil : MiaMotion.glide, value: current)
    }
}

struct MiaEpisodeLine: View {
    let episode: Episode
    let title: String
    let concealed: Bool
    let status: Progress
    let selected: Bool
    @Environment(\.yoruTheme) private var theme
    var body: some View {
        HStack(spacing: 16) {
            ProtectedStill(episode: episode, hidden: concealed, width: 90, height: 52)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(MiaType.serif(21)).lineLimit(1)
                if !status.watched && status.seconds > 3 {
                    HStack(spacing: 8) {
                        ProgressLine(fraction: status.fraction, tint: theme.accent, track: theme.divider).frame(maxWidth: 105)
                        Text(formatTime(status.seconds)).monospacedDigit()
                    }.foregroundStyle(theme.mutedText).font(.caption)
                }
            }
            Spacer(minLength: 0)
            if status.watched { Image(systemName: "checkmark").foregroundStyle(theme.accent) }
            Image(systemName: selected ? "checkmark.circle.fill" : "play.fill")
                .font(.system(size: 13)).foregroundStyle(theme.accent).frame(width: 32, height: 32)
                .background(theme.tint, in: Circle())
        }.padding(9).background(theme.card.opacity(0.52))
    }
}

extension YoruTheme {
    var miaPlayer: YoruTheme {
        switch self {
        case .sageDay, .sageNight: return .sageNight
        case .amberDay, .amberNight: return .amberNight
        default: return .miaNight
        }
    }
}
