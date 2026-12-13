import SwiftUI

struct Fold<Content: View>: View {
  let label: String
  var tint: Color
  @ViewBuilder var content: () -> Content
  @State private var expanded = false
  @Environment(\.accessibilityReduceMotion) var reduced
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Button {
        withAnimation(reduced ? nil : YoruMotion.selection) { expanded.toggle() }
      } label: {
        HStack {
          Text(label).font(bodyFont(15, true))
          Spacer()
          Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold))
            .rotationEffect(.degrees(expanded ? 90 : 0))
        }.foregroundColor(tint).frame(minHeight: 44).contentShape(Rectangle())
      }.accessibilityValue(expanded ? "Déplié" : "Replié")
      if expanded { content().transition(.opacity) }
    }
  }
}

extension Main {
  func librarySection(_ show: LibraryShow) -> some View {
    let expanded = openShows.contains(show.id)
    let items = show.items
    let selected =
      items.first { $0.id == m.last } ?? items.first {
        UserDefaults.standard.double(forKey: $0.id) < 0.97
      } ?? items.first
    return VStack(alignment: .leading, spacing: 8) {
      if let e = selected {
        HStack(spacing: 16) {
          Button {
            m.play(e)
          } label: {
            art(e.job.art, series: show.title).frame(width: 105, height: 84).clipShape(
              RoundedRectangle(cornerRadius: 13)
            )
            .overlay(
              Image(systemName: "play.circle.fill").font(.title).foregroundColor(.white).shadow(
                radius: 4))
          }.accessibilityLabel("Lire " + e.shortTitle)
          Button {
            withAnimation(reduced ? nil : YoruMotion.selection) {
              if expanded { openShows.remove(show.id) } else { openShows.insert(show.id) }
            }
          } label: {
            HStack(spacing: 14) {
              VStack(alignment: .leading, spacing: 6) {
                Text(show.title).font(display(23)).lineLimit(2).multilineTextAlignment(.leading)
                let n = show.seasons.count
                let season =
                  n > 1
                  ? "\(n) saisons  ·  " : show.seasons.first?.id.map { "Saison \($0)  ·  " } ?? ""
                Text(season + "\(items.count) épisode" + (items.count > 1 ? "s" : "")).font(
                  bodyFont(15, true)
                ).foregroundColor(theme.accent)
                let p = UserDefaults.standard.double(forKey: e.id)
                if p > 0 && p < 0.97 {
                  HStack {
                    Text(e.caption).font(bodyFont(14))
                    ProgressView(value: p).frame(maxWidth: 145)
                  }
                }
              }
              Spacer(minLength: 0)
              Image(systemName: "chevron.right").rotationEffect(.degrees(expanded ? 90 : 0))
                .padding(.trailing, 8)
            }.frame(minHeight: 78).contentShape(Rectangle())
          }.accessibilityValue(expanded ? "Déplié" : "Replié")
        }
      }
      if expanded {
        ForEach(show.seasons) { season in
          if show.seasons.count > 1 {
            Fold(
              label: season.id.map { "Saison \($0)  ·  \(season.items.count)" } ?? "Autres vidéos",
              tint: theme.accent
            ) {
              episodeRows(season.items)
            }
          } else {
            episodeRows(season.items)
          }
        }
      }
    }.padding(14).background(theme.card, in: RoundedRectangle(cornerRadius: 20))
  }

  func episodeRows(_ entries: [Episode]) -> some View {
    ForEach(entries) { e in
      Divider()
      HStack {
        Button {
          m.play(e)
        } label: {
          HStack(spacing: 14) {
            let p = UserDefaults.standard.double(forKey: e.id)
            Image(systemName: p >= 0.97 ? "checkmark.circle.fill" : "play.fill").frame(width: 32)
              .foregroundColor(theme.accent)
            VStack(alignment: .leading, spacing: 5) {
              let info = e.info
              Text(info.episode.map { "Épisode \($0)" } ?? e.title).font(bodyFont(17, true))
                .lineLimit(2)
              if let group = info.group {
                Text(group).font(bodyFont(13)).foregroundColor(theme.mutedText)
              }
              if p > 0 && p < 0.97 { ProgressView(value: p).frame(maxWidth: 180) }
            }
            Spacer()
          }.frame(minHeight: 48).contentShape(Rectangle())
        }
        Button {
          sharing = e
        } label: {
          Image(systemName: "square.and.arrow.up").frame(width: 46, height: 46).foregroundColor(
            theme.accent)
        }.accessibilityLabel("Partager la vidéo")
        if e.job.completed == nil {
          Image(systemName: "arrow.down.circle").foregroundColor(theme.accent).frame(width: 46)
            .accessibilityLabel("Lot en cours")
        } else {
          Button {
            removing = e
          } label: {
            Image(systemName: "trash").frame(width: 46, height: 46).foregroundColor(theme.mutedText)
          }.accessibilityLabel("Supprimer")
        }
      }
    }
  }
  func downloadHeading(_ title: String, _ season: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title).font(display(24)).lineLimit(3).accessibilityAddTraits(.isHeader)
      Text(season).font(bodyFont(15, true)).foregroundColor(theme.accent)
    }.padding(.horizontal, 4)
  }
  typealias SearchSection = DownloadSection<TorrentResult>
  func resultRow(_ e: SearchSection.Entry, _ title: String) -> some View {
    let r = e.row
    return Button {
      m.preview(r)
    } label: {
      HStack(spacing: 16) {
        VStack(alignment: .leading, spacing: 5) {
          Text(title + (e.info.group.map { "  ·  \($0)" } ?? "")).font(bodyFont(17, true))
          Text(r.title).font(bodyFont(14)).foregroundColor(theme.mutedText).lineLimit(2)
          Text("\(r.size)   ·   \(r.seeds) sources").font(bodyFont(14, true)).foregroundColor(
            theme.accent)
        }.multilineTextAlignment(.leading)
        Spacer()
        Image(systemName: "arrow.down.circle.fill").font(.title).foregroundColor(theme.accent)
      }.padding(14).background(
        theme.background.opacity(0.42), in: RoundedRectangle(cornerRadius: 15))
    }.disabled(m.busy)
  }
  @ViewBuilder func versions(_ entries: [SearchSection.Entry], _ title: String) -> some View {
    if let first = entries.first { resultRow(first, title) }
    if entries.count > 1 {
      Fold(label: "Autres versions · \(entries.count-1)", tint: theme.mutedText) {
        ForEach(entries.dropFirst()) { resultRow($0, title) }
      }.padding(.horizontal, 12)
    }
  }
  func searchSection(_ section: SearchSection) -> some View {
    VStack(alignment: .leading, spacing: 9) {
      downloadHeading(section.title, section.label)
      if !section.packs.isEmpty { versions(section.packs, "Pack de saison") }
      let first = section.packs.isEmpty ? section.episodes.first : nil
      if let first { versions(first.entries, "Épisode \(first.id)") }
      let rest = section.episodes.dropFirst(first == nil ? 0 : 1)
      if !rest.isEmpty {
        Fold(
          label: (first == nil ? "Épisodes disponibles" : "Autres épisodes") + " · \(rest.count)",
          tint: theme.accent
        ) {
          ForEach(rest) { versions($0.entries, "Épisode \($0.id)") }
        }.padding(.horizontal, 6)
      }
      ForEach(section.others) { resultRow($0, "Vidéo") }
    }.padding(15).background(theme.card, in: RoundedRectangle(cornerRadius: 20))
  }
}
