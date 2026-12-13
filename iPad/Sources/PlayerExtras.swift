import MobileVLCKit
import SwiftUI

extension Player {
  var markers: [Credit] { Credit.merge(localCredits, onlineCredits ? remoteCredits : []) }
  var duration: Double { max(0, Double(vlc.media?.length.intValue ?? 0) / 1000) }
  var seconds: Double { max(0, Double(vlc.time.intValue) / 1000) }
  func clearCredits() {
    lookup?.cancel()
    lookup = nil
    localCredits = []
    remoteCredits = []
    activeCredit = nil
    readChapters = false
    marking = nil
  }
  func loadChapters() {
    let d = duration
    guard d > 0 else { return }
    let chapters = vlc.chapterDescriptions(ofTitle: -1) as? [[String: Any]] ?? []
    let points: [(String, Double)] = chapters.prefix(300).compactMap { chapter in
      guard let time = chapter[VLCChapterDescriptionTimeOffset] as? NSNumber else { return nil }
      return (chapter[VLCChapterDescriptionName] as? String ?? "", time.doubleValue / 1000)
    }
    if points.isEmpty && player.ticks < 5 { return }
    readChapters = true
    let detected = Credit.chapters(points, duration: d)
    let saved =
      UserDefaults.standard.data(forKey: "credits." + current.id).flatMap {
        try? JSONDecoder().decode([Credit].self, from: $0)
      } ?? []
    localCredits = Credit.merge(saved.filter { $0.valid(for: d) }, detected)
    YoruLog.event("credits.chapters count=\(points.count) matches=\(localCredits.count)")
  }
  func updateCredit() {
    guard skipCredits, length > 0, player.pending == 0, !ended, !failure else {
      activeCredit = nil
      return
    }
    if !readChapters && player.ticks >= 2 { loadChapters() }
    if readChapters && onlineCredits && lookup == nil && Set(localCredits.map(\.kind)).count < 2 {
      let id = current.id
      let info = current.info
      let d = duration
      lookup = Task { @MainActor in
        guard let n = info.episode, n > 0 else { return }
        let season = info.seasons.first ?? 1
        let query = info.title + (season > 1 ? " " + SeasonNumber.suffix(season) : "")
        guard let anime = await ArtLoader.shared.resolve(query), !Task.isCancelled,
          let mal = anime.idMal, mal > 0, n <= (anime.episodes ?? Int.max)
        else { return }
        let titles = [anime.title.romaji, anime.name]
        guard
          titles.contains(where: {
            SeasonNumber.base($0).seriesKey == info.key
              && (SeasonNumber.first(in: $0) ?? 1) == season
          })
        else { return }
        do {
          let matches = try await Credit.fetch(mal: mal, episode: n, duration: d)
          guard !Task.isCancelled, id == current.id, onlineCredits else { return }
          remoteCredits = matches
          YoruLog.event("credits.online matches=\(matches.count)")
        } catch { if !Task.isCancelled { YoruLog.event("credits.unavailable", error) } }
      }
    }
    let t = seconds
    let marker = markers.first { $0.contains(t) }
    if activeCredit != marker { activeCredit = marker }
  }
  func skip(_ marker: Credit) {
    let d = duration
    guard marker.valid(for: d), marker.contains(seconds), vlc.isSeekable else { return }
    activeCredit = nil
    position = Float(min(marker.end, d - 0.1) / d)
    vlc.position = position
    YoruLog.event("credits.skip " + marker.kind.rawValue)
  }
  func finishMarker() {
    guard let marking else { return }
    let marker = Credit(kind: marking.kind, start: marking.start, end: seconds)
    guard marker.valid(for: duration) else { return }
    let key = "credits." + current.id
    let saved =
      UserDefaults.standard.data(forKey: key).flatMap {
        try? JSONDecoder().decode([Credit].self, from: $0)
      } ?? []
    UserDefaults.standard.set(try? JSONEncoder().encode(Credit.merge([marker], saved)), forKey: key)
    self.marking = nil
    loadChapters()
  }
  @ViewBuilder var markerTools: some View {
    if skipCredits && length > 0 {
      Divider()
      HStack {
        ForEach([Credit.Kind.op, .ed], id: \.self) { kind in
          Button {
            marking = Credit(kind: kind, start: seconds, end: seconds)
            tracksPanel = nil
            reveal()
          } label: {
            Text(kind == .op ? "Marquer l’intro" : "Marquer la fin").font(bodyFont(14, true)).frame(
              maxWidth: .infinity, minHeight: 44)
          }
        }
      }.foregroundColor(mint)
      if UserDefaults.standard.data(forKey: "credits." + current.id) != nil {
        Button("Effacer mes repères") {
          UserDefaults.standard.removeObject(forKey: "credits." + current.id)
          clearCredits()
          tracksPanel = nil
        }.foregroundColor(mint).padding(8)
      }
    }
  }
  @ViewBuilder func creditButton(_ bottom: CGFloat) -> some View {
    if !queue && tracksPanel == nil && !failure && !leaving && !ended && skipCredits && !dragging {
      Group {
        if let marking {
          HStack(spacing: 16) {
            Button {
              self.marking = nil
            } label: {
              Image(systemName: "xmark").frame(width: 44, height: 44)
            }.accessibilityLabel("Annuler")
            Button {
              finishMarker()
            } label: {
              Text(
                (8...300).contains(seconds - marking.start)
                  ? "Fin du générique" : "Sélectionne 8 à 300 s"
              ).frame(height: 44)
            }.disabled(!(8...300).contains(seconds - marking.start))
          }
        } else if let marker = activeCredit {
          Button {
            skip(marker)
          } label: {
            Label(
              marker.kind == .op ? "Passer l’intro" : "Passer le générique de fin",
              systemImage: "forward.end.fill"
            )
            .frame(height: 44)
          }
        }
      }.font(bodyFont(16, true)).padding(.horizontal, 18)
        .lens(22, Color(white: 0.1).opacity(0.94))
        .padding(.trailing, 24).padding(.bottom, visible ? bottom + 105 : max(25, bottom))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .animation(reduced ? nil : .easeInOut(duration: 0.18), value: visible)
    }
  }

  func restoreBrightness() {
    if let original = initialBrightness { UIScreen.main.brightness = original }
    initialBrightness = nil
    adjustment = nil
    rejectedDrag = false
  }
  func adjust(_ value: DragGesture.Value, size: CGSize) {
    guard sideGestures, !queue, tracksPanel == nil, !dragging, !leaving, !rejectedDrag else {
      return
    }
    if adjustment == nil {
      adjustment = SideDrag(
        x: value.startLocation.x, width: size.width, dx: value.translation.width,
        dy: value.translation.height, brightness: UIScreen.main.brightness, volume: CGFloat(volume))
      guard adjustment != nil else {
        rejectedDrag = true
        return
      }
    }
    guard let adjustment else { return }
    let v = adjustment.level(dy: value.translation.height, height: size.height)
    meterValue = v
    if adjustment.left {
      if initialBrightness == nil { initialBrightness = adjustment.initial }
      UIScreen.main.brightness = v
    } else {
      volume = Float(v)
      vlc.audio?.volume = Int32(v * 100)
    }
    last = Date()
  }
  @ViewBuilder var meter: some View {
    if let drag = adjustment {
      VStack(spacing: 12) {
        Image(
          systemName: drag.left
            ? "sun.max.fill" : (meterValue > 0 ? "speaker.wave.2.fill" : "speaker.slash.fill"))
        ZStack(alignment: .bottom) {
          Capsule().fill(.white.opacity(0.2)).frame(height: 112)
          Capsule().fill(mint).frame(height: 112 * meterValue)
        }.frame(width: 6)
        Text("\(Int((meterValue*100).rounded())) %").font(bodyFont(13, true)).monospacedDigit()
      }.frame(width: 68, height: 208).lens(32, .black.opacity(0.75))
        .padding(.horizontal, 28).frame(
          maxWidth: .infinity, maxHeight: .infinity, alignment: drag.left ? .leading : .trailing
        )
        .allowsHitTesting(false)
    }
  }
}
