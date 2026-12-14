import Combine
import SwiftUI
import UniformTypeIdentifiers

let ink = Color.black
let muted = Color.gray
let mint = Color(red: 0.64, green: 0.94, blue: 0.84)
func display(_ n: CGFloat) -> Font { .custom("BricolageGrotesque-Display", size: n) }
func bodyFont(_ n: CGFloat = 16, _ strong: Bool = false) -> Font {
  .custom(strong ? "BricolageGrotesque-Semibold" : "BricolageGrotesque-Regular", size: n)
}
struct Pill: ButtonStyle {
  var color: Color
  var contrast: Color {
    var r: CGFloat = 0
    var g: CGFloat = 0
    var b: CGFloat = 0
    var a: CGFloat = 0
    UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
    return r * 0.299 + g * 0.587 + b * 0.114 > 0.53 ? .black : .white
  }
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(bodyFont(16, true)).foregroundColor(contrast).padding(.horizontal, 19)
      .frame(height: 46)
      .lens(22, color).scaleEffect(
        x: configuration.isPressed ? 0.95 : 1, y: configuration.isPressed ? 0.9 : 1
      )
      .animation(
        configuration.isPressed ? YoruMotion.press : .spring(response: 0.36, dampingFraction: 0.65),
        value: configuration.isPressed)
  }
}
enum Tab: String, CaseIterable {
  case home = "Accueil"
  case library = "Bibliothèque"
  case player = "Lecture"
  case downloads = "Téléchargements"
  var icon: String {
    switch self {
    case .home: return "house"
    case .library: return "square.grid.2x2"
    case .player: return "play.rectangle"
    case .downloads: return "arrow.down.to.line"
    }
  }
}
struct Pick: Identifiable {
  let row: TorrentResult, preview: TorrentPreview
  var id: String { row.id }
}
@main struct Yoru: App {
  var body: some Scene { WindowGroup { Main() } }
}
@MainActor final class StateModel: ObservableObject {
  var shows = [LibraryShow]()
  var transfers = [DownloadSection<Job>]()
  var playlist = [Episode]()
  var sections = [DownloadSection<TorrentResult>]()
  @Published var snapshot = Snapshot() {
    didSet {
      if snapshot.episodes != oldValue.episodes { shows = LibraryShow.group(snapshot.episodes) }
      if snapshot.active != oldValue.active {
        transfers = DownloadSection.group(snapshot.active, name: \.name)
      }
    }
  }
  @Published var message: String?
  @Published var tab: Tab = .home
  @Published var anime: [Anime] = []
  @Published var query = ""
  @Published var results: [TorrentResult] = [] {
    didSet {
      sections = DownloadSection.group(
        results, name: \.title, preferred: SeasonNumber.first(in: query))
    }
  }
  @Published var busy = false
  @Published var searched = false
  @Published var art: String?
  @Published var pick: Pick?
  enum PlayerAction {
    case select(Tab)
    case settings
  }
  let playerActions = PassthroughSubject<PlayerAction, Never>()
  @Published var playerControls = true
  @Published var playing: Episode?
  @Published var last = UserDefaults.standard.string(forKey: "last")
  var current: Episode? { snapshot.episodes.first { $0.id == last } }
  let engine = Engine()
  @Published var storage = StorageReport()
  func testStorage() async { storage = await engine.report() }
  var searchID = UUID()
  func start() async {
    YoruLog.event("startup")
    do { try await engine.restore() } catch {
      await testStorage()
      if storage.verified { message = error.localizedDescription }
    }
    await testStorage()
    await refresh()
    do { anime = try await Anime.trending() } catch {}
  }
  func refresh() async {
    do {
      snapshot = try await engine.snapshot()
      UIApplication.shared.isIdleTimerDisabled =
        playing != nil || snapshot.active.contains { !$0.paused }
    } catch { message = error.localizedDescription }
  }
  func play(_ e: Episode) {
    last = e.id
    UserDefaults.standard.set(e.id, forKey: "last")
    playlist = shows.first { $0.id == e.info.key }?.playlist(start: e) ?? [e]
    playerControls = true
    playing = e
    UIApplication.shared.isIdleTimerDisabled = true
  }
  func search(_ a: Anime? = nil) {
    if let a {
      query = a.title.romaji.replacingOccurrences(
        of: "(?i) (?:[0-9]+(st|nd|rd|th) season|season [0-9]+).*$", with: "",
        options: .regularExpression)
      art = a.bannerImage ?? a.coverImage.large
    }
    let q = query.trimmed
    guard !q.isEmpty else { return }
    tab = .downloads
    let key = UUID()
    searchID = key
    busy = true
    searched = false
    results = []
    let light = UserDefaults.standard.bool(forKey: "light")
    let saved = UserDefaults.standard.string(forKey: "torrentGroups") ?? "Judas,NekoTrix,Ironclad"
    let minimum = UserDefaults.standard.integer(forKey: "minimumSeeds")
    var accounts = saved.split(separator: ",").map(String.init)
    if light { accounts += ["SubsPlease", "Erai-raws"].filter { !accounts.contains($0) } }
    Task {
      do {
        let hits = try await TorrentSearch.search(q, accounts: accounts, light: light)
        guard key == searchID else { return }
        results = hits.filter { $0.seeds >= minimum }
        searched = true
      } catch { if key == searchID { message = error.localizedDescription } }
      if key == searchID { busy = false }
    }
  }
  func preview(_ row: TorrentResult) {
    if let issue = storage.error {
      message = issue
      return
    }
    busy = true
    Task {
      defer { busy = false }
      do { pick = Pick(row: row, preview: try await TorrentSearch.preview(row)) } catch {
        YoruLog.event("metadata.failed", error)
        message = error.localizedDescription
      }
    }
  }
  func perform(_ operation: @escaping () async throws -> Void) {
    Task {
      do { try await operation() } catch {
        YoruLog.event("operation.failed", error)
        await testStorage()
        message = error.localizedDescription
      }
      await refresh()
    }
  }
}
struct Main: View {
  @StateObject var m = StateModel()
  @AppStorage("theme") var theme = YoruTheme.framboise
  @AppStorage("light") var light = false
  @AppStorage("showRecommendations") var recommendations = true
  @AppStorage("romanized") var romanized = false
  @AppStorage("animatePlaybackButtons") var animate = true
  @AppStorage("lightweight") var lightweight = false
  @State var settings = false
  @AppStorage("hidePlayerNavigationWithControls") var hidePlayerBar = true
  @State var openShows = Set<String>()
  @State var importing = false
  @State var sharing: Episode?
  @State var removing: Episode?
  @State var stopping: Job?
  @Environment(\.scenePhase) var phase
  @Environment(\.accessibilityReduceMotion) var reduced
  @Environment(\.accessibilityReduceTransparency) var solid
  let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()
  var pages: some View {
    GeometryReader { geo in
      ZStack(alignment: .top) {
        theme.background.ignoresSafeArea()
        RadialGradient(
          colors: [theme.glow.opacity(0.06), .clear], center: .topTrailing, startRadius: 0,
          endRadius: 620
        ).ignoresSafeArea()
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 24) {
            if m.storage.error != nil {
              Button {
                settings = true
              } label: {
                HStack {
                  Image(systemName: "folder.badge.questionmark")
                  Text("Choisir le dossier des téléchargements").font(bodyFont(16, true))
                  Spacer()
                  Image(systemName: "chevron.right")
                }.padding(17).background(theme.tint, in: RoundedRectangle(cornerRadius: 16))
              }
            }
            switch m.tab {
            case .home: home(geo.size.width)
            case .downloads: downloads
            case .library: library
            case .player:
              if let e = m.current ?? m.snapshot.episodes.first { hero(e, nil, geo.size.width) }
              library
            }
          }.frame(maxWidth: .infinity, alignment: .leading).padding(
            .horizontal, geo.size.width < 550 ? 14 : 29
          ).padding(.top, 17).padding(.bottom, 40)
        }.id(m.tab).transition(.opacity).padding(.top, 72)
      }
    }
    .font(bodyFont()).foregroundColor(theme.primary).tint(theme.accent).preferredColorScheme(
      theme.colorScheme
    )
    .buttonStyle(SpringPress())
  }
  var stage: some View {
    pages.allowsHitTesting(m.playing == nil)
      .accessibilityHidden(m.playing != nil)
      .overlay {
        if let e = m.playing {
          Player(start: e, list: m.playlist, m: m) {
            next in
            m.last = next.id
            UserDefaults.standard.set(next.id, forKey: "last")
          }
          .environment(\.colorScheme, .dark)
          .ignoresSafeArea()
          .transition(.opacity)
          .zIndex(5)
        }
      }
      .overlay(alignment: .top) {
        GeometryReader { geo in
          header(geo.size.width)
        }.frame(height: m.playing == nil ? 66 : 54)
      }
      .statusBar(hidden: m.playing != nil)
      .animation(
        reduced || !animate || lightweight
          ? nil : .timingCurve(0.22, 0.76, 0.26, 1, duration: 0.22),
        value: m.playing != nil
      )
  }
  var body: some View {
    stage.onChange(of: m.playing == nil) { closed in if closed { Task { await m.refresh() } } }
      .transaction {
        if !animate || lightweight || reduced {
          $0.animation = nil
          $0.disablesAnimations = true
        }
      }
      .animation(reduced || !animate || lightweight ? nil : .easeOut(duration: 0.18), value: m.tab)
      .animation(reduced ? nil : YoruMotion.selection, value: theme)
      .task { await m.start() }
      .onReceive(timer) { _ in
        if phase == .active && !m.snapshot.active.isEmpty { Task { await m.refresh() } }
      }
      .onChange(of: phase) { p in if p != .active { Task { await m.engine.checkpoint() } } }
      .sheet(item: $sharing) { episode in SharePanel(url: episode.url) }
      .sheet(isPresented: $settings) { preferences }

      .sheet(item: $m.pick) { p in
        PickerView(item: p, theme: theme) { selection in
          m.pick = nil
          m.perform { try await m.engine.add(p.row, p.preview, selection, art: m.art) }
        }
      }
      .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
        do {
          let url = try result.get()
          let opened = url.startAccessingSecurityScopedResource()
          defer { if opened { url.stopAccessingSecurityScopedResource() } }
          let (row, p) = try TorrentSearch.local(url)
          m.art = nil
          m.pick = Pick(row: row, preview: p)
        } catch { m.message = error.localizedDescription }
      }
      .alert(
        "Yoru", isPresented: Binding(get: { m.message != nil }, set: { if !$0 { m.message = nil } })
      ) {
        Button("Fermer", role: .cancel) {}
      } message: {
        Text(m.message ?? "")
      }
      .alert(
        "Supprimer cet épisode ?",
        isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
        presenting: removing
      ) { e in
        Button("Supprimer", role: .destructive) {
          m.perform {
            try await m.engine.delete(e.job, path: e.path)
            UserDefaults.standard.removeObject(forKey: e.id)
          }
        }
        Button("Annuler", role: .cancel) {}
      } message: { e in
        Text(e.title)
      }
      .alert(
        "Annuler le transfert et effacer ses fichiers ?",
        isPresented: Binding(get: { stopping != nil }, set: { if !$0 { stopping = nil } }),
        presenting: stopping
      ) { j in
        Button("Effacer", role: .destructive) { m.perform { try await m.engine.delete(j) } }
        Button("Retour", role: .cancel) {}
      } message: { j in
        Text(j.name)
      }
  }
  func header(_ w: CGFloat) -> some View {
    let cinema = m.playing != nil
    let shown = !cinema || !hidePlayerBar || m.playerControls
    return YoruHeader(
      selection: Binding(
        get: { m.playing == nil ? m.tab : .player },
        set: { t in
          if m.playing != nil {
            m.playerActions.send(.select(t))
          } else if t == .player, let current = m.current {
            m.play(current)
          } else {
            m.tab = t
          }
        }), width: w, theme: cinema ? .nuit : theme, transfers: m.snapshot.active.count,
      cinema: cinema
    ) {
      if m.playing != nil { m.playerActions.send(.settings) } else { settings = true }
    }
    .environment(\.colorScheme, cinema ? .dark : theme.colorScheme)
    .opacity(shown ? 1 : 0)
    .accessibilityHidden(!shown).allowsHitTesting(shown)
    .animation(reduced || !animate || lightweight ? nil : .easeOut(duration: 0.18), value: shown)
  }
  func art(_ link: String?, fallback: String? = nil, series: String? = nil) -> some View {
    Artwork(link: link, fallback: fallback, series: series, theme: theme)
  }
  func hero(_ e: Episode?, _ a: Anime?, _ width: CGFloat) -> some View {
    let compact = width < 670
    let edge: CGFloat = compact ? 18 : 26
    return VStack(alignment: .leading, spacing: 10) {
      Text(e != nil ? "Reprendre" : "À découvrir").font(bodyFont(15, true)).foregroundColor(
        theme.accent)
      Text(e?.seriesTitle ?? (romanized ? a?.title.romaji : a?.name) ?? "Ta bibliothèque").font(
        .custom("BricolageGrotesque-Display", fixedSize: compact ? 31 : 42)
      )
      .lineLimit(2).minimumScaleFactor(0.62)
      if let e {
        if !e.caption.isEmpty { Text(e.caption).font(bodyFont(15, true)) }
        ProgressView(value: UserDefaults.standard.double(forKey: e.id)).frame(maxWidth: 210)
      } else if let a {
        Text(
          ([a.seasonYear.map(String.init)] + a.genres.prefix(2).map { Optional($0) }).compactMap {
            $0
          }.joined(separator: "   ·   ")
        ).foregroundColor(.white.opacity(0.8))
      }
      Button {
        if let e { m.play(e) } else if let a { m.search(a) } else { m.tab = .downloads }
      } label: {
        Label(
          e != nil
            ? "Reprendre la lecture" : a == nil ? "Ajouter un anime" : "Trouver les épisodes",
          systemImage: e != nil ? "play.fill" : "arrow.right")
      }.lineLimit(1).minimumScaleFactor(0.7).buttonStyle(Pill(color: theme.accent))
        .background(
          GeometryReader { frame in
            Color.clear.onAppear {
              let rect = frame.frame(in: .named("hero"))
              YoruLog.event("home.action y=\(Int(rect.minY)) bottom=\(Int(rect.maxY))")
            }
          })
    }.foregroundColor(.white)
      .frame(maxWidth: compact ? .infinity : width * 0.62, alignment: .leading)
      .padding(.horizontal, edge).padding(.vertical, 24)
      .frame(maxWidth: .infinity, minHeight: compact ? 270 : 306, alignment: .leading)
      .fixedSize(horizontal: false, vertical: true)
      .coordinateSpace(name: "hero")
      .background(
        GeometryReader { frame in
          Color.clear.onAppear { YoruLog.event("home.height=\(Int(frame.size.height))") }
        }
      )
      .background {
        ZStack {
          art(
            e?.job.art ?? a?.bannerImage ?? a?.coverImage.large, fallback: a?.coverImage.large,
            series: e?.seriesTitle)
          LinearGradient(
            stops: [
              .init(color: .black.opacity(0.93), location: 0),
              .init(color: .black.opacity(0.73), location: 0.38),
              .init(color: .black.opacity(0.08), location: 1),
            ], startPoint: .leading, endPoint: .trailing)
        }
      }.clipShape(RoundedRectangle(cornerRadius: 23))
      .overlay(
        RoundedRectangle(cornerRadius: 23).strokeBorder(theme.divider).allowsHitTesting(false))
  }
  @ViewBuilder func home(_ width: CGFloat) -> some View {
    hero(
      m.current,
      m.current == nil && recommendations ? m.anime.first(where: { $0.bannerImage != nil }) : nil,
      width)
    if recommendations && !m.anime.isEmpty {
      Text("À découvrir").font(display(28))
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHStack(alignment: .top, spacing: 17) {
          ForEach(m.anime) { a in
            Button {
              m.search(a)
            } label: {
              VStack(alignment: .leading, spacing: 9) {
                art(a.coverImage.large, fallback: a.coverImage.medium).frame(
                  width: 148, height: 211
                ).clipShape(
                  RoundedRectangle(cornerRadius: 15))
                Text(romanized ? a.title.romaji : a.name).font(bodyFont(16, true)).lineLimit(2)
                  .fixedSize(
                    horizontal: false, vertical: true)
              }.frame(width: 148, alignment: .leading)
            }
          }
        }
      }
    }
    if !m.snapshot.episodes.isEmpty { library }
  }
  @ViewBuilder var library: some View {
    HStack {
      Text("Bibliothèque").font(display(30))
      Spacer()
      Button {
        m.tab = .downloads
      } label: {
        Image(systemName: "plus").frame(width: 44, height: 44).background(theme.tint, in: Circle())
      }
    }
    if m.snapshot.episodes.isEmpty {
      VStack(spacing: 18) {
        Image(systemName: "rectangle.stack").font(.system(size: 40)).foregroundColor(theme.accent)
        Text("Tes épisodes téléchargés apparaîtront ici.").multilineTextAlignment(.center)
        Button("Trouver un anime") { m.tab = .downloads }.buttonStyle(Pill(color: theme.accent))
      }.frame(maxWidth: .infinity).padding(.vertical, 60).background(
        theme.card, in: RoundedRectangle(cornerRadius: 20))
    }
    ForEach(m.shows) { librarySection($0) }
  }
  @ViewBuilder var downloads: some View {
    Text("Téléchargements").font(display(31))
    HStack {
      Image(systemName: "magnifyingglass")
      TextField("Rechercher un anime", text: $m.query).submitLabel(.search).onSubmit { m.search() }
        .onChange(of: m.query) { _ in if m.tab == .downloads && !m.busy { m.art = nil } }
      if !m.query.isEmpty {
        Button {
          m.query = ""
          m.results = []
          m.searched = false
          m.art = nil
          m.searchID = UUID()
          m.busy = false
        } label: {
          Image(systemName: "xmark.circle.fill").frame(width: 38, height: 44)
        }
      }
      Button("Chercher") { m.search() }.buttonStyle(Pill(color: theme.accent)).disabled(m.busy)
    }.padding(9).lens(20, theme.card.opacity(0.5), blur: true)
    HStack {
      Button {
        importing = true
      } label: {
        Label("Ouvrir un .torrent", systemImage: "folder").padding(13).background(
          theme.tint, in: Capsule())
      }
      Spacer()
      if m.busy {
        ProgressView()
      } else {
        Button {
          settings = true
        } label: {
          Text(light ? "Priorité 720p" : "Sources").foregroundColor(theme.accent)
        }
      }
    }
    ForEach(m.transfers) { section in
      VStack(alignment: .leading, spacing: 10) {
        downloadHeading(section.title, section.label)
        ForEach(section.entries) { entry in
          let j = entry.row
          let s = m.snapshot.states[j.id]
          VStack(alignment: .leading, spacing: 10) {
            Text(
              (entry.info.episode.map { "Épisode \($0)" }
                ?? (entry.info.isPack ? "Pack de saison" : "Vidéo"))
                + (entry.info.group.map { "  ·  \($0)" } ?? "")
            ).font(bodyFont(16, true))
            ProgressView(value: s?.progress ?? 0)
            HStack {
              Text("\(Int((s?.progress ?? 0)*100)) %   ·   " + (s?.label ?? "Démarrage")).font(
                bodyFont(15))
              Spacer()
              Button {
                m.perform { try await m.engine.toggle(j) }
              } label: {
                Image(systemName: j.paused ? "play.fill" : "pause.fill").frame(
                  width: 44, height: 44)
              }
              Button {
                stopping = j
              } label: {
                Image(systemName: "trash").frame(width: 44, height: 44)
              }
            }
          }.padding(12).background(
            theme.background.opacity(0.42), in: RoundedRectangle(cornerRadius: 15))
        }
      }.padding(15).background(theme.card, in: RoundedRectangle(cornerRadius: 20))
    }
    if !m.snapshot.active.isEmpty {
      Text(
        "Garde Yoru ouvert. Chaque épisode terminé apparaît dans la bibliothèque. La suppression individuelle est disponible à la fin du lot."
      ).foregroundColor(
        theme.mutedText)
    }
    if m.searched {
      Text(
        m.results.isEmpty
          ? "Aucun résultat. Essaie un titre plus court." : "Résultats · \(m.results.count)"
      ).font(display(23))
    }
    ForEach(m.sections) { searchSection($0) }
  }
  var preferences: some View {
    Preferences(m: m, theme: $theme, light: $light)
  }
}

struct Preferences: View {
  @ObservedObject var m: StateModel
  @Binding var theme: YoruTheme
  @Binding var light: Bool
  @Environment(\.dismiss) var dismiss
  @Environment(\.accessibilityReduceMotion) var reduced
  @State private var choosing = false
  @State private var checking = false
  @State private var problem: String?
  func card<Content: View>(_ title: String, _ icon: String, @ViewBuilder content: () -> Content)
    -> some View
  {
    VStack(alignment: .leading, spacing: 15) {
      Label(title, systemImage: icon).font(display(21)).foregroundColor(theme.accent)
      content()
    }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
      .lens(21, theme.card.opacity(0.86), blur: false)
      .overlay(RoundedRectangle(cornerRadius: 21).strokeBorder(theme.divider))
  }
  var storage: some View {
    card("Stockage", "internaldrive") {
      let r = m.storage
      HStack {
        if checking {
          ProgressView()
        } else {
          Image(systemName: r.verified ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            .foregroundColor(r.verified ? theme.accent : .orange)
        }
        Text(
          checking
            ? "Test en cours…" : r.verified ? "Lecture et écriture vérifiées" : "Accès à vérifier"
        ).font(bodyFont(16, true))
        Spacer()
        if let n = r.free { Text(sizeText(n) + " libres").foregroundColor(theme.mutedText) }
      }
      if let total = r.total, let free = r.free, total > 0 {
        ProgressView(value: max(0, min(1, 1 - Double(free) / Double(total)))).tint(theme.accent)
      }
      if let error = problem ?? r.error {
        Text(error).font(bodyFont(15)).fixedSize(horizontal: false, vertical: true)
      }
      if r.verified {
        Text(r.path).font(.system(size: 12, design: .monospaced)).foregroundColor(theme.mutedText)
          .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
      }
      HStack {
        if m.snapshot.jobs.isEmpty {
          Button {
            choosing = true
          } label: {
            Label("Choisir un dossier", systemImage: "folder")
          }
          .buttonStyle(Pill(color: theme.accent))
        }
        Button {
          checking = true
          problem = nil
          Task {
            await m.testStorage()
            checking = false
          }
        } label: {
          Label("Tester", systemImage: "arrow.clockwise").padding(.horizontal, 16).frame(height: 46)
            .background(theme.tint, in: Capsule())
        }
      }.disabled(checking)
      Text(
        m.snapshot.jobs.isEmpty
          ? "Dans « Sur mon iPad », sélectionne un dossier local. Yoru y créera son propre sous-dossier YoruPad."
          : "Le dossier reste fixe tant que la bibliothèque contient des épisodes ou des transferts."
      )
      .font(bodyFont(14)).foregroundColor(theme.mutedText).fixedSize(
        horizontal: false, vertical: true)
    }
  }
  var appearance: some View {
    card("Apparence", "paintpalette") {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 12)], spacing: 14) {
        ForEach(YoruTheme.allCases) { t in
          Button {
            withAnimation(reduced ? nil : YoruMotion.selection) { theme = t }
          } label: {
            VStack(alignment: .leading, spacing: 7) {
              HStack {
                Image(systemName: "moon.stars.fill").foregroundColor(t.accent)
                Spacer()
                if t == theme {
                  Image(systemName: "checkmark.circle.fill").foregroundColor(t.accent)
                }
              }
              Text(t.name).font(bodyFont(16, true)).foregroundColor(t.primary)
            }.padding(12)
              .background(
                LinearGradient(
                  colors: [t.background, t.card], startPoint: .topLeading, endPoint: .bottomTrailing
                ), in: RoundedRectangle(cornerRadius: 15)
              )
              .overlay(
                RoundedRectangle(cornerRadius: 15).strokeBorder(
                  t == theme ? theme.accent : theme.divider, lineWidth: t == theme ? 2 : 1))
          }
        }
      }
    }
  }
  enum SectionID: String, CaseIterable {
    case appearance = "Apparence"
    case playback = "Lecture"
    case subtitles = "Sous-titres"
    case library = "Bibliothèque"
    case downloads = "Téléchargements"
    var icon: String {
      switch self {
      case .appearance: return "paintpalette"
      case .playback: return "play.rectangle"
      case .subtitles: return "captions.bubble"
      case .library: return "square.grid.2x2"
      case .downloads: return "arrow.down.to.line"
      }
    }
  }
  @State var section: SectionID = .appearance
  @AppStorage("lightweight") var lightweight = false
  @AppStorage("animatePlaybackButtons") var animate = true
  @AppStorage("lowercaseInterface") var lowercase = false
  @AppStorage("showSeekButtons") var showSeek = true
  @AppStorage("seekButtonSeconds") var seek = 10
  @AppStorage("playerControlsTimeout") var timeout = 3
  @AppStorage("hidePlayerNavigationWithControls") var hideBar = true
  @AppStorage("autoAdvanceAtEnding") var autoNext = true
  @AppStorage("preferredSubtitle") var sub = "FR"
  @AppStorage("preferredAudio") var audio = "JP"
  @AppStorage("showRecommendations") var recommendations = true
  @AppStorage("minimumSeeds") var seeds = 0
  @AppStorage("torrentGroups") var groups = "Judas,NekoTrix,Ironclad"
  @AppStorage("artRevision") var revision = 0
  @AppStorage("romanized") var romanized = false
  @AppStorage("showEpisodeTitle") var showTitle = true
  @AppStorage("subtitleDelay") var delay = 0
  @AppStorage("showArtworkBlur") var glow = true
  @AppStorage("showVolume") var showVolume = true
  @AppStorage("sideGestures") var sideGestures = false
  @AppStorage("skipCredits") var skipCredits = true
  @AppStorage("onlineCredits") var onlineCredits = true
  @State var reloaded = false
  func setting(_ text: String, _ binding: Binding<Bool>) -> some View {
    Toggle(isOn: binding) { Text(text).fixedSize(horizontal: false, vertical: true) }.toggleStyle(
      SwitchToggleStyle(tint: theme.accent))
  }
  func options<T: Hashable>(_ binding: Binding<T>, _ values: [T], _ label: @escaping (T) -> String)
    -> some View
  {
    HStack(spacing: 4) {
      ForEach(values, id: \.self) { v in
        Button {
          binding.wrappedValue = v
        } label: {
          Text(label(v)).font(bodyFont(14, true)).frame(maxWidth: .infinity, minHeight: 40)
            .foregroundColor(v == binding.wrappedValue ? theme.accent : theme.mutedText)
            .background(v == binding.wrappedValue ? theme.tint : .clear, in: Capsule())
        }
      }
    }.padding(3).background(theme.background.opacity(0.6), in: Capsule())
  }
  func source(_ label: String, _ id: String) -> some View {
    setting(
      label,
      Binding(
        get: { groups.split(separator: ",").contains(Substring(id)) },
        set: { enabled in
          var values = groups.split(separator: ",").map(String.init).filter { $0 != id }
          if enabled { values.append(id) }
          if !values.isEmpty { groups = values.joined(separator: ",") }
        }))
  }
  @ViewBuilder var content: some View {
    switch section {
    case .appearance:
      appearance
      card("Interface", "sparkles") {
        setting("Fonds floutés", $glow)
        setting("Libellés en minuscules", $lowercase)
        setting("Interface légère", $lightweight)
        setting("Animer les boutons et panneaux", $animate)
      }
    case .playback:
      card("Commandes", "play.rectangle") {
        setting("Afficher les boutons de saut", $showSeek)
        if showSeek { options($seek, [5, 10, 15, 30]) { "\($0) s" } }
        setting("Afficher le volume", $showVolume)
        setting("Gestes latéraux", $sideGestures)
        Text(
          "Glisse verticalement à gauche pour la luminosité et à droite pour le volume du lecteur."
        ).font(bodyFont(14)).foregroundColor(theme.mutedText)
        setting("Afficher la bulle du titre", $showTitle)
        setting("Masquer la barre avec les commandes", $hideBar)
        Text("Masquer les commandes après")
        options($timeout, [2, 3, 5, 8, 0]) { $0 == 0 ? "Jamais" : "\($0) s" }
      }
      card("Épisodes", "forward.end") {
        setting("Enchaîner à la fin de l’épisode", $autoNext)
        setting("Proposer de passer l’intro et la fin", $skipCredits)
        if skipCredits {
          setting("Compléter les chapitres avec AniSkip", $onlineCredits)
          Text(
            "Si un repère manque, Yoru recherche le titre sur AniList puis envoie l’identifiant de la série et le numéro d’épisode à AniSkip."
          ).font(bodyFont(14)).foregroundColor(theme.mutedText)
        }
        Text("Piste audio préférée")
        options($audio, ["JP", "FR", "EN", "AUTO"]) { $0 == "AUTO" ? "Auto" : $0 }
        Text("Appliquée à la prochaine ouverture.").font(bodyFont(14)).foregroundColor(
          theme.mutedText)
      }
    case .subtitles:
      card("Langue préférée", "captions.bubble") {
        options($sub, ["FR", "JP", "EN", "OFF"]) { $0 == "OFF" ? "Aucun" : $0 }
        Text(
          "Les pistes de dialogue complètes sont privilégiées. Tu peux aussi choisir une piste dans le lecteur."
        ).font(bodyFont(15)).foregroundColor(theme.mutedText)
      }
      card("Synchronisation", "clock") {
        Stepper("Décalage  \(delay) ms", value: $delay, in: -5000...5000, step: 100)
        Button("Réinitialiser") { delay = 0 }.foregroundColor(theme.accent)
      }
    case .library:
      card("Découverte", "photo.on.rectangle") {
        setting("Afficher les recommandations", $recommendations)
        setting("Titres en japonais romanisé", $romanized)
        Button {
          Task {
            await ArtLoader.shared.clear()
            if let items = try? await Anime.trending() { m.anime = items }
            revision += 1
            reloaded = true
          }
        } label: {
          Label(
            reloaded ? "Actualisation lancée" : "Recharger les affiches",
            systemImage: "arrow.clockwise"
          ).foregroundColor(theme.accent)
        }
      }
      storage
    case .downloads:
      card("Sources", "arrow.down.to.line") {
        source("Judas", "Judas")
        source("Trix", "NekoTrix")
        source("Ironclad", "Ironclad")
        source("ASW", "AkihitoSubsWeeklies")
        source("EMBER", "Ember_Encodes")
        source("Erai-raws", "Erai-raws")
        source("SubsPlease", "SubsPlease")
        Text("Au moins une source doit rester active.").font(bodyFont(14)).foregroundColor(
          theme.mutedText)
      }
      card("Recherche", "slider.horizontal.3") {
        Stepper("Sources minimum   \(seeds)", value: $seeds, in: 0...100)
        setting("Priorité au 720p", $light)
        Text(
          "Le mode 720p inclut aussi SubsPlease et Erai-raws. Garde Yoru ouvert pendant les transferts."
        ).font(bodyFont(14)).foregroundColor(theme.mutedText)
      }
      storage
    }
  }
  var sidebar: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Image(theme.colorScheme == .dark ? "YoruCatDark" : "YoruCatLight")
          .renderingMode(.original).resizable().scaledToFit().frame(width: 32, height: 32)
          .accessibilityHidden(true)
        Text("Yoru").font(.custom("InstrumentSerif-Italic", size: 32))
      }.padding(.horizontal, 13).padding(.bottom, 19)
      ForEach(SectionID.allCases, id: \.self) { item in
        Button {
          section = item
        } label: {
          HStack(spacing: 10) {
            Image(systemName: item.icon).frame(width: 22)
            Text(item.rawValue).font(bodyFont(16, true)).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
          }.padding(.horizontal, 13).frame(height: 46)
            .foregroundColor(item == section ? theme.accent : theme.primary)
            .background(item == section ? theme.tint : .clear, in: Capsule())
        }
      }
      Spacer()
      Text(
        "Yoru pour iPad  ·  "
          + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
      ).font(bodyFont(14)).foregroundColor(theme.mutedText).padding(
        .leading, 12)
    }.padding(.vertical, 25).padding(.horizontal, 12).frame(width: 204)
      .background(theme.card.opacity(0.45))
  }
  var body: some View {
    GeometryReader { geo in
      HStack(spacing: 0) {
        if geo.size.width >= 664 { sidebar }
        VStack(spacing: 0) {
          HStack {
            Text(section.rawValue).font(display(32))
            Spacer()
            Button {
              dismiss()
            } label: {
              Image(systemName: "xmark").frame(width: 44, height: 44).lens(22, theme.tint)
            }.accessibilityLabel("Fermer")
          }.padding(.horizontal, 23).padding(.vertical, 14)
          if geo.size.width < 664 {
            HStack {
              ForEach(SectionID.allCases, id: \.self) { item in
                Button {
                  section = item
                } label: {
                  VStack(spacing: 4) {
                    Image(systemName: item.icon)
                    Text(item.rawValue).font(bodyFont(12, true)).lineLimit(1).minimumScaleFactor(
                      0.7)
                  }.frame(maxWidth: .infinity, minHeight: 52).foregroundColor(
                    section == item ? theme.accent : theme.primary
                  )
                  .background(
                    item == section ? theme.tint : .clear, in: RoundedRectangle(cornerRadius: 16))
                }
              }
            }.padding(.horizontal, 14)
          }
          ScrollView {
            VStack(spacing: 17) { content }.padding(22)
          }.id(section).transition(reduced || !animate ? .opacity : YoruMotion.page)
        }
      }.background(theme.background.ignoresSafeArea())
        .animation(reduced || !animate ? nil : YoruMotion.selection, value: section)
    }.buttonStyle(SpringPress()).font(bodyFont()).foregroundColor(theme.primary).tint(theme.accent)
      .preferredColorScheme(theme.colorScheme)
      .task {
        if m.storage.error != nil { section = .library }
        checking = true
        await m.testStorage()
        checking = false
      }
      .fileImporter(isPresented: $choosing, allowedContentTypes: [.folder]) { result in
        guard case .success(let folder) = result else { return }
        checking = true
        problem = nil
        Task {
          do {
            try await m.engine.useFolder(folder)
            try await m.engine.restore()
          } catch { problem = error.localizedDescription }
          await m.testStorage()
          await m.refresh()
          checking = false
        }
      }
  }
}
struct PickerView: View {
  let item: Pick, theme: YoruTheme
  let submit: (Set<Int>) -> Void
  @Environment(\.dismiss) var dismiss
  @State var selected: Set<Int> = []
  var files: [TorrentFile] { item.preview.files.filter { $0.isVideo } }
  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack {
        Text("Épisodes").font(display(29))
        Spacer()
        Button("Annuler") { dismiss() }
      }
      Text(item.row.title).lineLimit(3)
      Button(selected.count == files.count ? "Tout désélectionner" : "Tout sélectionner") {
        selected = selected.count == files.count ? [] : Set(files.map(\.id))
      }
      ScrollView {
        LazyVStack {
          ForEach(files) { f in
            Button {
              if !selected.insert(f.id).inserted { selected.remove(f.id) }
            } label: {
              HStack {
                Image(systemName: selected.contains(f.id) ? "checkmark.circle.fill" : "circle")
                  .foregroundColor(theme.accent)
                Text(f.path).lineLimit(3).multilineTextAlignment(.leading).foregroundColor(
                  theme.primary)
                Spacer()
                Text(sizeText(f.bytes)).foregroundColor(theme.mutedText)
              }.padding(12).background(theme.card, in: RoundedRectangle(cornerRadius: 12))
            }
          }
        }
      }
      Button("Télécharger · " + sizeText(item.preview.bytes(selected: selected))) {
        submit(selected)
      }
      .buttonStyle(Pill(color: theme.accent)).disabled(selected.isEmpty).opacity(
        selected.isEmpty ? 0.4 : 1
      ).frame(maxWidth: .infinity)
    }.padding(24).background(theme.background.ignoresSafeArea()).onAppear {
      selected = Set(files.map(\.id))
    }
  }
}

struct SharePanel: UIViewControllerRepresentable {
  let url: URL
  func makeUIViewController(context: Context) -> UIActivityViewController {
    UIActivityViewController(activityItems: [url], applicationActivities: nil)
  }
  func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
