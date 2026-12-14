import AVFoundation
import Combine
import MobileVLCKit
import SwiftUI

final class Playback: ObservableObject {
  var vlc = VLCMediaPlayer()
  weak var host: UIView?
  weak var canvas: UIImageView?
  var episode: Episode?
  var pending: Float = 0
  var ticks = 0
  var software = false
  var manualSubs = false
  var autoSelected = false
  var receivedImage = false
  var positionKey: String? { episode?.id }
  func open(_ e: Episode, compatibility: Bool, resume: Float? = nil) {
    guard let host, host.window != nil, host.bounds.width > 0 else { return }
    if episode != nil {
      save()
      vlc.stop()
      vlc.drawable = nil
    }
    canvas?.removeFromSuperview()
    let surface = UIImageView(frame: host.bounds)
    surface.contentMode = .scaleAspectFit
    surface.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    surface.backgroundColor = .black
    host.addSubview(surface)
    canvas = surface
    software = compatibility
    receivedImage = false
    autoSelected = false
    manualSubs = false
    episode = e
    ticks = 0
    pending = resume ?? UserDefaults.standard.float(forKey: e.id)
    if pending > 0.97 { pending = 0 }
    let audio = UserDefaults.standard.string(forKey: "preferredAudio") ?? "JP"
    let lang = ["JP": "jpn,ja", "FR": "fre,fra,fr", "EN": "eng,en"][audio]
    let options = [
      "--stats", "--no-video-title-show",
      "--sub-language=fre,fra,fr,eng,en",
    ]
    vlc = VLCMediaPlayer(
      options: options + (lang.map { ["--audio-language=" + $0] } ?? [])
        + (software
          ? [
            "--codec=dav1d,avcodec,all", "--avcodec-hw=none", "--avcodec-threads=3",
            "--avcodec-skiploopfilter=1",
          ] : []))
    if software { YoruInstallFrames(vlc, surface) } else { vlc.drawable = surface }
    let media = VLCMedia(url: e.url)
    vlc.media = media
    YoruLog.event(
      "playback.open output=" + (software ? "frames" : "native")
        + " width=\(Int(host.bounds.width))")
    vlc.play()
  }
  func save() {
    if let key = positionKey, vlc.position > 0, pending == 0 {
      UserDefaults.standard.set(vlc.position, forKey: key)
    }
  }
  func end() {
    save()
    vlc.stop()
    vlc.drawable = nil
    canvas?.removeFromSuperview()
    episode = nil
    host = nil
  }
  func tracks(_ subs: Bool) -> [(id: Int32, name: String)] {
    let names = (subs ? vlc.videoSubTitlesNames : vlc.audioTrackNames) as? [String] ?? []
    let ids = (subs ? vlc.videoSubTitlesIndexes : vlc.audioTrackIndexes) as? [NSNumber] ?? []
    return zip(ids, names).map { ($0.int32Value, $0.int32Value < 0 ? "Désactivés" : $1) }
  }
  func language(_ name: String) -> String { PadSubtitles.language(name) }
  func chooseSubs() {
    guard !manualSubs, !autoSelected else { return }
    let preferred = UserDefaults.standard.string(forKey: "preferredSubtitle") ?? "FR"
    if preferred == "OFF" {
      if vlc.currentVideoSubTitleIndex >= 0 { vlc.currentVideoSubTitleIndex = -1 }
      return
    }
    let choices = tracks(true).filter { $0.id >= 0 }
    guard !choices.isEmpty else { return }
    func weight(_ name: String) -> Int {
      let lang = language(name)
      let partial = PadSubtitles.partial(name)
      return
        (lang == preferred ? 100 : lang == "FR" ? 70 : lang == "EN" ? 50 : lang == "JP" ? 25 : 0)
        - (partial ? 65 : 0)
    }
    if let best = choices.max(by: { weight($0.name) < weight($1.name) }) {
      if ticks < 5 && language(best.name) != preferred { return }
      if vlc.currentVideoSubTitleIndex != best.id { vlc.currentVideoSubTitleIndex = best.id }
      vlc.currentVideoSubTitleDelay = UserDefaults.standard.integer(forKey: "subtitleDelay") * 1000
      autoSelected = true
      YoruLog.event("subs.auto " + language(best.name) + " count=\(choices.count)")
    }
  }
  func observeFrame() {
    guard let media = vlc.media, let canvas else { return }
    let s = media.statistics
    let visible =
      software
      ? canvas.image != nil
      : vlc.hasVideoOut && canvas.subviews.count > 0 && s.displayedPictures > 0
    if !receivedImage && visible {
      receivedImage = true
      YoruLog.event("video.presented")
    }
    if [2, 8, 16, 40].contains(ticks) {
      let size = vlc.videoSize
      let info = (media.tracksInformation as? [[String: Any]])?.first {
        ($0[VLCMediaTracksInformationType] as? String) == VLCMediaTracksInformationTypeVideo
      }
      let codec = (info?[VLCMediaTracksInformationCodec] as? NSNumber)?.uint32Value ?? 0
      YoruLog.event(
        "video codec=\(codec) size=\(Int(size.width))x\(Int(size.height)) tracks=\(vlc.numberOfVideoTracks) selected=\(vlc.currentVideoTrackIndex) decoded=\(s.decodedVideo) shown=\(s.displayedPictures) lost=\(s.lostPictures) surface=\(visible) subs=\(vlc.currentVideoSubTitleIndex)"
      )
    }
  }
}

final class MovieHost: UIViewController {
  var ready: ((UIView) -> Void)?
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
  }
  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    guard view.window != nil, view.bounds.width > 0, view.bounds.height > 0, ready != nil else {
      return
    }
    DispatchQueue.main.async { [weak self] in
      guard let self, self.view.window != nil else { return }
      self.ready?(self.view)
    }
  }
  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    view.layoutIfNeeded()
    ready?(view)
  }
}
struct Screen: UIViewControllerRepresentable {
  let player: Playback
  let start: () -> Void
  func makeUIViewController(context: Context) -> MovieHost {
    let controller = MovieHost()
    controller.ready = { v in
      player.host = v
      if player.episode == nil { start() }
    }
    return controller
  }
  func updateUIViewController(_ controller: MovieHost, context: Context) {}
  static func dismantleUIViewController(_ controller: MovieHost, coordinator: ()) {
    controller.ready = nil
  }
}
func timeText(_ seconds: Int) -> String {
  let n = max(0, seconds)
  return n >= 3600
    ? String(format: "%d:%02d:%02d", n / 3600, (n / 60) % 60, n % 60)
    : String(format: "%02d:%02d", n / 60, n % 60)
}

struct Player: View {
  let start: Episode, list: [Episode]
  @ObservedObject var m: StateModel
  @AppStorage("theme") var theme = YoruTheme.framboise
  @AppStorage("light") var light = false
  @State var settings = false
  @State var resumeAfterSettings = false
  @State var leaving = false
  @State var videoAspect: CGFloat = 16.0 / 9.0
  @State var tracksPanel: Bool?
  let changed: (Episode) -> Void
  @AppStorage("showSeekButtons") var showSeek = true
  @AppStorage("showVolume") var showVolume = true
  @AppStorage("seekButtonSeconds") var seek = 10
  @AppStorage("playerControlsTimeout") var timeout = 3
  @AppStorage("hidePlayerNavigationWithControls") var hideBar = true
  @AppStorage("autoAdvanceAtEnding") var autoNext = true
  @AppStorage("showEpisodeTitle") var showTitle = true
  @AppStorage("subtitleDelay") var delay = 0
  @AppStorage("preferredSubtitle") var sub = "FR"
  @Environment(\.scenePhase) var phase
  @Environment(\.accessibilityReduceMotion) var reduced
  @StateObject var player = Playback()
  @AppStorage("sideGestures") var sideGestures = false
  @AppStorage("skipCredits") var skipCredits = true
  @AppStorage("onlineCredits") var onlineCredits = true
  @State var adjustment: SideDrag?
  @State var rejectedDrag = false
  @State var meterValue: CGFloat = 0
  @State var initialBrightness: CGFloat?
  @State var localCredits: [Credit] = []
  @State var remoteCredits: [Credit] = []
  @State var activeCredit: Credit?
  @State var marking: Credit?
  @State var readChapters = false
  @State var lookup: Task<Void, Never>?
  @State var index = 0
  var visible: Bool {
    get { m.playerControls }
    nonmutating set { if m.playerControls != newValue { m.playerControls = newValue } }
  }
  @State var playing = false
  @State var failure = false
  @State var ended = false
  @State var length = 0
  @State var position: Float = 0
  @State var dragging = false
  @State var last = Date()
  @State var queue = false
  @State var retried = false
  @State var volume: Float = 1
  @State var priorVolume: Float = 1
  @GestureState private var pressingLanguage = false
  @State private var pressTask: Task<Void, Never>?
  @State private var preview: (episode: String, original: Int32, manual: Bool, delay: Int)?
  @State private var held = false
  @State var subtitle = "ST"
  @State var compatibility = false
  let clock = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()
  var vlc: VLCMediaPlayer { player.vlc }
  var current: Episode { list.indices.contains(index) ? list[index] : start }
  var motion: Animation? { reduced ? nil : YoruMotion.reveal }
  func reveal() {
    last = Date()
    if !dragging && !visible && player.episode != nil { position = max(0, min(1, vlc.position)) }
    visible = true
  }
  func open(_ i: Int, mode: Bool? = nil, resume: Float? = nil) {
    guard list.indices.contains(i) else { return }
    endLanguagePress()
    clearCredits()
    index = i
    position = resume ?? 0
    length = 0
    ended = false
    failure = false
    queue = false
    reveal()
    subtitle = "ST"
    if mode == nil { retried = false }
    tracksPanel = nil
    let key = "renderer." + list[i].job.folder
    let saved = UserDefaults.standard.object(forKey: key) as? Bool
    compatibility = mode ?? saved ?? list[i].isAV1
    player.open(list[i], compatibility: compatibility, resume: resume)
    changed(list[i])
  }
  func switchRenderer(manual: Bool) {
    let target = !compatibility
    retried = true
    if manual { UserDefaults.standard.set(target, forKey: "renderer." + current.job.folder) }
    let p = player.pending > 0 ? player.pending : max(0, vlc.position)
    open(index, mode: target, resume: p)
  }
  func tick() {
    guard player.episode != nil else { return }
    playing = vlc.isPlaying
    if vlc.state == .error {
      if !retried {
        switchRenderer(manual: false)
        return
      }
      if !failure { YoruLog.event("playback.error") }
      failure = true
      visible = true
      return
    }
    if vlc.state == .ended {
      if !ended {
        ended = true
        visible = true
        UserDefaults.standard.set(1.0, forKey: current.id)
        if autoNext && index + 1 < list.count { open(index + 1) }
      }
      return
    }
    if let media = vlc.media { length = Int(media.length.intValue) / 1000 }
    if !dragging && (visible || marking != nil) { position = max(0, min(1, vlc.position)) }
    if playing {
      player.ticks += 1
      if player.ticks == 1 { vlc.audio?.volume = Int32(volume * 100) }
      if player.ticks <= 8 && vlc.videoSize.height > 0 && vlc.videoSize.width > 0 {
        videoAspect = vlc.videoSize.width / vlc.videoSize.height
      }
      if player.ticks == 3 && vlc.currentVideoTrackIndex < 0,
        let ids = vlc.videoTrackIndexes as? [NSNumber],
        let first = ids.first(where: { $0.int32Value >= 0 })
      {
        vlc.currentVideoTrackIndex = first.int32Value
      }
      if player.ticks <= 16 { player.chooseSubs() }
      if player.ticks <= 16 || player.ticks == 40 { player.observeFrame() }
      if player.ticks == 12 && !player.receivedImage && !retried {
        YoruLog.event("video.retry")
        switchRenderer(manual: false)
        return
      }
      if player.ticks == 16 && retried && !player.receivedImage
        && vlc.media?.statistics.displayedPictures == 0
      {
        failure = true
        visible = true
      }
      if player.pending > 0 && vlc.isSeekable && length > 0 {
        vlc.position = player.pending
        player.pending = 0
      }
      if player.ticks % 8 == 0 { player.save() }
      if !pressingLanguage && !dragging && !queue && marking == nil && tracksPanel == nil && !failure
        && timeout > 0 && Date().timeIntervalSince(last) > Double(timeout)
      {
        visible = false
      }
    }
    updateCredit()
    if visible {
      let selected = vlc.currentVideoSubTitleIndex
      subtitle =
        selected < 0
        ? "Aucun" : player.language(player.tracks(true).first { $0.id == selected }?.name ?? "")
    }
  }
  func setVolume(_ value: Float) {
    volume = value
    vlc.audio?.volume = Int32(value * 100)
    reveal()
  }
  func playPause() {
    reveal()
    if ended || failure {
      open(index)
    } else if playing {
      vlc.pause()
      playing = false
    } else {
      vlc.play()
      playing = true
    }
  }
  func tool(_ icon: String, _ title: String, _ action: @escaping () -> Void) -> some View {
    Button {
      reveal()
      action()
    } label: {
      Image(systemName: icon).font(.system(size: 17, weight: .medium)).frame(width: 45, height: 44)
        .lens(20, .white.opacity(0.06))
    }.accessibilityLabel(title)
  }
  func changeLanguage(temporary: Bool) {
    guard let episode = player.positionKey else { return }
    let tracks = player.tracks(true)
    let original = vlc.currentVideoSubTitleIndex
    guard let id = PadSubtitles.alternate(tracks, active: original),
          let choice = tracks.first(where: { $0.id == id }) else {
      if !temporary { tracksPanel = true }
      return
    }
    if temporary {
      preview = (episode, original, player.manualSubs, vlc.currentVideoSubTitleDelay)
    }
    player.manualSubs = true
    vlc.currentVideoSubTitleIndex = id
    vlc.currentVideoSubTitleDelay = delay * 1000
    subtitle = player.language(choice.name)
  }

  func endLanguagePress() {
    pressTask?.cancel()
    pressTask = nil
    defer { preview = nil }
    guard let saved = preview, saved.episode == player.positionKey else { return }
    player.manualSubs = saved.manual
    vlc.currentVideoSubTitleIndex = saved.original
    vlc.currentVideoSubTitleDelay = saved.delay
    subtitle = saved.original < 0 ? "Aucun" :
      player.language(player.tracks(true).first { $0.id == saved.original }?.name ?? "")
  }

  var languageButton: some View {
    Text(subtitle == "Aucun" ? "ST" : subtitle)
      .font(bodyFont(14, true)).frame(width: 44, height: 44)
      .lens(20, preview == nil ? .white.opacity(0.06) : mint.opacity(0.35))
      .contentShape(Rectangle())
      .gesture(DragGesture(minimumDistance: 0)
        .updating($pressingLanguage) { _, down, _ in down = true }
        .onChanged { _ in
          guard pressTask == nil else { return }
          reveal()
          tracksPanel = nil
          queue = false
          held = false
          pressTask = Task { @MainActor in
            do { try await Task.sleep(nanoseconds: 300_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            held = true
            changeLanguage(temporary: true)
          }
        }.onEnded { v in
          let tap = !held && pressTask != nil && abs(v.translation.width) < 22 && abs(v.translation.height) < 22
          endLanguagePress()
          if tap { changeLanguage(temporary: false) }
          reveal()
        })
      .onChange(of: pressingLanguage) { down in if !down { endLanguagePress() } }
      .accessibilityAddTraits(.isButton)
      .accessibilityLabel("Langue des sous-titres, " + subtitle)
      .accessibilityHint("Toucher pour alterner français et japonais. Maintenir pour un aperçu.")
      .accessibilityAction { reveal(); changeLanguage(temporary: false) }
  }

  func trackMenu(_ subs: Bool) -> some View {
    tool(subs ? "captions.bubble" : "waveform", subs ? "Pistes de sous-titres" : "Audio et rendu") {
      endLanguagePress()
      queue = false
      tracksPanel = tracksPanel == subs ? nil : subs
    }
  }
  var timeline: some View {
    HStack(spacing: 11) {
      Text(timeText(Int(Float(length) * position)))
      GeometryReader { g in
        let track = max(1, g.size.width - 16)
        let x = CGFloat(position) * track
        let h: CGFloat = dragging ? 6 : 4
        ZStack(alignment: .leading) {
          Capsule().fill(.white.opacity(0.23)).frame(width: track, height: h)
          Capsule().fill(mint).frame(width: x, height: h)
          Circle().fill(.white).frame(width: dragging ? 14 : 9, height: dragging ? 14 : 9).shadow(
            radius: 2
          ).offset(x: x - (dragging ? 7 : 4.5))
          if dragging {
            Text(timeText(Int(Float(length) * position))).font(bodyFont(16, true)).frame(
              width: 90, height: 42
            ).lens(20, .black.opacity(0.65), blur: true)
              .offset(x: max(0, min(track - 90, x - 45)), y: -49).transition(
                .scale.combined(with: .opacity))
          }
        }.padding(.horizontal, 8).frame(
          width: g.size.width, height: g.size.height, alignment: .leading
        )
        .contentShape(Rectangle()).gesture(
          DragGesture(minimumDistance: 0).onChanged { v in
            guard length > 0 else { return }
            if !dragging { withAnimation(motion) { dragging = true } }
            position = Float(max(0, min(1, (v.location.x - 8) / track)))
            reveal()
          }.onEnded { _ in
            if dragging {
              player.pending = 0
              vlc.position = position
            }
            withAnimation(motion) { dragging = false }
            reveal()
          })
      }.frame(height: 34)
      Text(timeText(length))
    }.font(.system(size: 14, weight: .medium, design: .rounded)).monospacedDigit()
  }
  func footer(_ compact: Bool) -> some View {
    VStack(spacing: 2) {
      timeline
      HStack(spacing: 8) {
        HStack(spacing: 5) {
          Button {
            if volume > 0 {
              priorVolume = volume
              setVolume(0)
            } else {
              setVolume(priorVolume)
            }
          } label: {
            Image(systemName: volume > 0 ? "speaker.wave.2" : "speaker.slash").frame(
              width: 38, height: 44)
          }
          if showVolume {
            Slider(value: Binding(get: { volume }, set: setVolume), in: 0...1).tint(mint).frame(
              width: compact ? 64 : 86)
          }
          if showSeek {
            tool("gobackward.\(seek)", "Reculer de \(seek) secondes") {
              vlc.jumpBackward(Int32(seek))
            }
            tool("goforward.\(seek)", "Avancer de \(seek) secondes") {
              vlc.jumpForward(Int32(seek))
            }
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
        HStack(spacing: 9) {
          tool("backward.end.fill", "Épisode précédent") { open(index - 1) }.disabled(index == 0)
          Button(action: playPause) {
            ZStack {
              Image(systemName: "play.fill").scaleEffect(playing ? 0.48 : 1).opacity(
                playing ? 0 : 1)
              Image(systemName: "pause.fill").scaleEffect(playing ? 1 : 0.48).opacity(
                playing ? 1 : 0)
            }.font(.system(size: 22, weight: .semibold)).animation(
              reduced ? nil : YoruMotion.selection, value: playing
            )
            .frame(width: 64, height: 48).lens(23, mint.opacity(0.30))
          }.accessibilityLabel(playing ? "Pause" : "Lecture")
          tool("forward.end.fill", "Épisode suivant") { open(index + 1) }.disabled(
            index + 1 >= list.count)
        }
        HStack(spacing: 6) {
          trackMenu(false)
          languageButton
          trackMenu(true)
          tool("list.bullet", "Liste de lecture") {
            tracksPanel = nil
            withAnimation(motion) { queue.toggle() }
          }
          tool("arrow.down.right.and.arrow.up.left", "Quitter la lecture") { leave() }
        }.frame(maxWidth: .infinity, alignment: .trailing)
      }
    }.padding(.horizontal, 15).padding(.bottom, 5).padding(.top, 1).lens(
      26, Color(white: 0.065).opacity(0.90), blur: false)
  }
  var playlist: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Liste de lecture").font(display(23)).padding(.horizontal, 14)
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(spacing: 5) {
            ForEach(list.indices, id: \.self) { i in
              let e = list[i]
              Button {
                open(i)
              } label: {
                HStack(spacing: 12) {
                  Image(
                    systemName: i == index
                      ? "play.fill"
                      : UserDefaults.standard.double(forKey: e.id) > 0.97 ? "checkmark" : "play"
                  ).foregroundColor(mint)
                  Text(e.caption.isEmpty ? e.seriesTitle : e.caption).font(bodyFont(15, true))
                    .lineLimit(2)
                  Spacer()
                }.padding(.horizontal, 15).frame(minHeight: 46).background(
                  i == index ? mint.opacity(0.17) : .clear, in: Capsule()
                ).contentShape(Capsule())
              }.id(i)
            }
          }
        }.onAppear { proxy.scrollTo(index, anchor: .center) }
      }
    }.padding(.horizontal, 9).padding(.vertical, 17).frame(width: 288).lens(
      27, .black.opacity(0.78), blur: true)
  }
  func leave(_ tab: Tab? = nil) {
    endLanguagePress()
    guard !leaving else { return }
    leaving = true
    restoreBrightness()
    clearCredits()
    player.save()
    vlc.pause()
    if let tab { m.tab = tab }
    queue = false
    tracksPanel = nil
    m.playing = nil
  }
  func handleHeader(_ action: StateModel.PlayerAction) {
    guard !leaving, m.playing?.id == start.id else { return }
    switch action {
    case .select(let tab) where tab != .player:
      leave(tab)
    case .select:
      queue = false
      tracksPanel = nil
      reveal()
    case .settings:
      queue = false
      tracksPanel = nil
      reveal()
      resumeAfterSettings = vlc.isPlaying
      vlc.pause()
      settings = true
    }
  }
  var barMotion: Animation? {
    if reduced { return nil }
    return visible
      ? .spring(response: 0.39, dampingFraction: 0.86, blendDuration: 0.12)
      : .timingCurve(0.35, 0, 0.35, 1, duration: 0.26)
  }
  func top(_ space: CGFloat) -> some View {
    VStack(spacing: 0) {
      // The persistent header belongs to Main. Reserve its height above the title.
      Color.clear.frame(height: 54).allowsHitTesting(false)
      if showTitle {
        HStack(spacing: 12) {
          Text(current.seriesTitle).font(
            .custom("InstrumentSerif-Italic", size: space > 135 ? 32 : 25)
          )
          .lineLimit(1).minimumScaleFactor(0.76)
          if !current.caption.isEmpty {
            Circle().fill(mint.opacity(0.68)).frame(width: 3, height: 3)
            Text(current.caption).font(bodyFont(14, true)).foregroundColor(.white.opacity(0.72))
              .fixedSize()
          }
        }.padding(.horizontal, 16).frame(height: space > 135 ? 50 : 36)
          .lens(space > 135 ? 23 : 18, Color(white: 0.085).opacity(0.9))
          .padding(.horizontal, 14).padding(.top, 3)
          .frame(maxWidth: .infinity, alignment: .leading)
          .opacity(visible ? 1 : 0)
          .id(current.id).transition(.opacity.combined(with: .offset(x: -7)))
          .animation(reduced ? nil : YoruMotion.selection, value: current.id)
      }
    }.padding(.top, space >= 94 ? 2 : 1)
      .background(
        LinearGradient(
          colors: [.black.opacity(0.86), .black.opacity(0.57), .clear], startPoint: .top,
          endPoint: .bottom
        ).padding(.bottom, -22))
  }
  func trackList(_ subs: Bool) -> some View {
    let values = player.tracks(subs)
    let selected = subs ? vlc.currentVideoSubTitleIndex : vlc.currentAudioTrackIndex
    return VStack(alignment: .leading, spacing: 10) {
      Text(subs ? "Sous-titres" : "Audio et vidéo").font(display(23)).padding(.horizontal, 10)
      if values.isEmpty { Text("Aucune piste disponible").padding(12) }
      ScrollView {
        LazyVStack(spacing: 4) {
          ForEach(values, id: \.id) { item in
            Button {
              if subs {
                player.manualSubs = true
                vlc.currentVideoSubTitleIndex = item.id
                subtitle = item.id < 0 ? "Aucun" : player.language(item.name)
              } else {
                vlc.currentAudioTrackIndex = item.id
              }
              tracksPanel = nil
              reveal()
            } label: {
              HStack(spacing: 9) {
                Image(systemName: "checkmark").foregroundColor(mint).opacity(
                  selected == item.id ? 1 : 0)
                Text(item.name).font(bodyFont(15, selected == item.id)).multilineTextAlignment(
                  .leading
                ).lineLimit(2)
                Spacer()
              }.padding(.horizontal, 10).frame(minHeight: 44).background(
                selected == item.id ? mint.opacity(0.14) : .clear, in: Capsule()
              ).contentShape(Rectangle())
            }
          }
        }
      }.frame(maxHeight: CGFloat(max(1, values.count)) * 48)
      if !subs {
        markerTools
        Divider()
        Button {
          tracksPanel = nil
          switchRenderer(manual: true)
        } label: {
          Label(
            compatibility ? "Passer au rendu natif" : "Rendu de compatibilité",
            systemImage: "rectangle.on.rectangle"
          )
          .font(bodyFont(15, true)).foregroundColor(mint).padding(10)
        }
      }
    }.padding(14).frame(width: 324).lens(24, .black.opacity(0.82), blur: true)
  }
  var body: some View {
    GeometryReader { g in
      let margin = max(0, (g.size.height - g.size.width / videoAspect) / 2)
      let bottom = max(margin > 128 ? 21 : 3, player.host?.window?.safeAreaInsets.bottom ?? 0)
      ZStack(alignment: .topLeading) {
        Color.black
        Screen(player: player) { open(list.firstIndex(of: start) ?? 0) }
          .frame(width: g.size.width, height: g.size.height).allowsHitTesting(false)
        Color.clear.contentShape(Rectangle()).onTapGesture {
          if tracksPanel != nil || queue {
            queue = false
            tracksPanel = nil
            reveal()
          } else if visible {
            visible = false
          } else {
            reveal()
          }
        }.simultaneousGesture(
          DragGesture(minimumDistance: 14).onChanged { v in
            adjust(v, size: g.size)
          }.onEnded { _ in
            if let drag = adjustment {
              YoruLog.event(drag.left ? "gesture.brightness" : "gesture.volume")
            }
            rejectedDrag = false
            adjustment = nil
          })
        VStack(spacing: 0) {
          top(margin)
            .offset(y: visible || reduced || !hideBar ? 0 : -14).opacity(
              visible || !hideBar ? 1 : 0
            )
            .animation(barMotion, value: visible)
          Spacer(minLength: 0)
          if failure {
            Button("Image indisponible · Changer de rendu") { switchRenderer(manual: true) }
              .font(bodyFont(16, true)).padding(14).lens(22, .black.opacity(0.7), blur: true)
          }
          footer(g.size.width < 900).allowsHitTesting(visible)
            .padding(.horizontal, 20).padding(.bottom, bottom)
            .offset(y: visible || reduced ? 0 : 19).opacity(visible ? 1 : 0)
            .animation(barMotion, value: visible)
        }.allowsHitTesting((visible || !hideBar) && !leaving).accessibilityHidden(
          !visible && hideBar)
        creditButton(bottom)
        meter
        ZStack(alignment: .bottomTrailing) {
          if queue { playlist.transition(reduced ? .opacity : YoruMotion.panel) }
          if let subs = tracksPanel {
            trackList(subs).id(subs).transition(
              reduced
                ? .opacity
                : .opacity.combined(with: .scale(scale: 0.93, anchor: .bottomTrailing)).combined(
                  with: .offset(y: 12)))
          }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
          .padding(.top, 100).padding(.trailing, 18).padding(.bottom, bottom + 101)
          .animation(motion, value: queue).animation(motion, value: tracksPanel)
      }.frame(width: g.size.width, height: g.size.height)
    }.ignoresSafeArea().background(Color.black.ignoresSafeArea()).foregroundColor(.white)
      .buttonStyle(SpringPress(small: true)).preferredColorScheme(.dark).statusBar(hidden: true)
      .sheet(
        isPresented: $settings,
        onDismiss: {
          reveal()
          if resumeAfterSettings && phase == .active { vlc.play() }
        }
      ) { Preferences(m: m, theme: $theme, light: $light) }
      .onAppear {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        reveal()
      }
      .onChange(of: sideGestures) { enabled in if !enabled { restoreBrightness() } }
      .onChange(of: onlineCredits) { _ in clearCredits() }
      .onChange(of: skipCredits) { _ in clearCredits() }
      .onChange(of: delay) { v in vlc.currentVideoSubTitleDelay = v * 1000 }
      .onChange(of: sub) { _ in
        player.manualSubs = false
        player.autoSelected = false
        player.chooseSubs()
      }
      .onReceive(m.playerActions, perform: handleHeader)
      .onReceive(clock) { _ in if !leaving && !settings { tick() } }
      .onChange(of: phase) { p in
        if p != .active { endLanguagePress(); restoreBrightness() }
        if p == .background {
          player.save()
          vlc.pause()
          reveal()
        }
      }
      .onDisappear {
        endLanguagePress()
        if !settings {
          restoreBrightness()
          clearCredits()
          player.end()
          if m.playing == nil {
            try? AVAudioSession.sharedInstance().setActive(
              false, options: .notifyOthersOnDeactivation)
          }
        }
      }
  }
}
