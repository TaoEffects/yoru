import Foundation

enum SeasonNumber {
  static func first(in name: String) -> Int? {
    for regex in [
      #"(?i)\b(?:season\s*|saison\s*|s)(\d{1,2})(?=\b|e\d)"#,
      #"(?i)\b(\d{1,2})(?:st|nd|rd|th)\s+season\b"#,
    ] {
      if let value = name.capture(regex).flatMap({ Int($0[1]) }) { return value }
    }
    return nil
  }

  static func base(_ name: String) -> String {
    name.replacingPattern(
      #"(?i)[ ._-]+(?:(?:season|saison)\s*\d{1,2}|s\d{1,2}|\d{1,2}(?:st|nd|rd|th)\s+season)(?:\s+(?:part|cour)\s*\d+)?$"#
    ).trimmed
  }

  static func suffix(_ number: Int) -> String {
    let endings = [1: "st", 2: "nd", 3: "rd"]
    let ending = (11...13).contains(number % 100) ? "th" : endings[number % 10, default: "th"]
    return String(number) + ending + " Season"
  }
}

extension String {
  var seriesKey: String {
    let key = folding(
      options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
      locale: Locale(identifier: "en_US_POSIX")
    )
    .replacingPattern(#"[^\p{L}\p{N}]+"#)
    return key.isEmpty ? self : key
  }
}

// Parse once when the library or search changes, not for each progress update.
struct SeriesInfo {
  let title: String
  let seasons: [Int]
  let episode: Int?
  let group: String?
  let isPack: Bool
  var key: String { title.seriesKey }
  var seasonLabel: String {
    switch seasons.count {
    case 0: return "Saison non précisée"
    case 1: return "Saison \(seasons[0])"
    default: return "Saisons " + seasons.map(String.init).joined(separator: ", ")
    }
  }
  init(_ name: String, parent: String? = nil, path: String? = nil) {
    let r = ReleaseName(name)
    let short = r.title.capture(
      #"(?i)^(?:S(\d{1,2})[ ._-]*)?(?:E|Ep\.?\s*|Episode\s*)?(\d{1,4})(?:v\d+)?(?:\b|$)"#)
    let useParent =
      parent != nil
      && (r.title.isEmpty
        || (r.episode == nil && short != nil
          && (short?[0] == r.title || short?[0].first?.isNumber == false)))
    let base = useParent ? ReleaseName(parent ?? name).title : r.title
    let simple = base.replacingPattern(
      #"(?i)\s*\((?:season\s*\d+|batch|complete|multi[ -]?subs|vostfr)[^)]*\).*$"#
    )
    .replacingPattern(
      #"(?i)[ ._-]+(?:\d{1,4}\s*[-–~]\s*\d{1,4}|batch|complete|collection|pack|season\s*\d{1,2}|saison\s*\d{1,2})\b.*$"#
    ).trimmed
    let clean = SeasonNumber.base(simple)
    title = clean.isEmpty ? (base.isEmpty ? name : base) : clean
    group = r.group
    let season =
      r.season ?? SeasonNumber.first(in: name) ?? path.flatMap { SeasonNumber.first(in: $0) }
      ?? parent.flatMap { SeasonNumber.first(in: $0) }
    if parent == nil,
      let range = name.capture(
        #"(?i)\bS(?:eason\s*)?(\d{1,2})\s*(?:[-–~]|to)\s*S?(?:eason\s*)?(\d{1,2})\b"#),
      let first = Int(range[1]), let last = Int(range[2]), first <= last
    {
      seasons = Array(first...last)
    } else {
      seasons = season.map { [$0] } ?? []
    }
    let isRange =
      parent == nil
      && name.match(
        #"(?i)(?:\b(?:S\d{1,2}[ ._-]*)?(?:E|EP\.?\s*|Episode\s+)|[ ._-])\d{1,4}\s*[-–~]\s*(?:S\d{1,2}E|E)?\d{1,4}\b"#
      ) != nil
    episode = isRange ? nil : r.episode ?? (useParent ? short.flatMap { Int($0[2]) } : nil)
    isPack =
      episode == nil
      && (isRange || season != nil
        || name.match(#"(?i)\b(batch|complete|collection|pack|saisons?)\b"#) != nil)
  }
}
private final class ParsedEpisode {
  static let cache: NSCache<NSString, ParsedEpisode> = {
    let c = NSCache<NSString, ParsedEpisode>()
    c.countLimit = 1024
    return c
  }()
  let info: SeriesInfo
  init(_ episode: Episode) {
    info = SeriesInfo(episode.url.lastPathComponent, parent: episode.job.name, path: episode.path)
  }
}
extension Episode {
  var info: SeriesInfo {
    let key = (job.name + "\u{0}" + id) as NSString
    if let cached = ParsedEpisode.cache.object(forKey: key) { return cached.info }
    let parsed = ParsedEpisode(self)
    ParsedEpisode.cache.setObject(parsed, forKey: key)
    return parsed.info
  }
}
struct LibraryShow: Identifiable {
  struct Season: Identifiable {
    let id: Int?
    let items: [Episode]
  }
  let id: String
  let title: String
  let seasons: [Season]
  var items: [Episode] { seasons.flatMap(\.items) }
  static func group(_ episodes: [Episode]) -> [Self] {
    let rows = episodes.map { ($0, $0.info) }
    var seen = Set<String>()
    let grouped = Dictionary(grouping: rows) { $0.1.key }
    return rows.compactMap { _, info in
      let key = info.key
      guard seen.insert(key).inserted, let series = grouped[key] else { return nil }
      let bySeason = Dictionary(grouping: series) { $0.1.seasons.first }
      let seasons = bySeason.keys.sorted { ($0 ?? Int.max) < ($1 ?? Int.max) }.map { season in
        let ordered = (bySeason[season] ?? []).sorted { a, b in
          let x = a.1.episode ?? Int.max
          let y = b.1.episode ?? Int.max
          if x != y { return x < y }
          return a.0.id.localizedStandardCompare(b.0.id) == .orderedAscending
        }
        return Season(id: season, items: ordered.map { $0.0 })
      }
      return Self(id: key, title: info.title, seasons: seasons)
    }
  }
  func playlist(start: Episode) -> [Episode] {
    // Only one encode of each episode in the queue, preserving the selected file.
    var seen = Set<[Int]>()
    let chosen = start.info
    return items.filter { e in
      let info = e.info
      guard let n = info.episode else { return true }
      if n == chosen.episode && info.seasons == chosen.seasons { return e.id == start.id }
      return seen.insert(info.seasons + [n]).inserted
    }
  }
}

struct DownloadSection<Row: Identifiable>: Identifiable {
  struct Key: Hashable { let name: String, seasons: [Int] }
  struct Entry: Identifiable {
    let row: Row
    let info: SeriesInfo
    var id: Row.ID { row.id }
  }
  struct Versions: Identifiable {
    let id: Int
    let entries: [Entry]
  }
  let id: Key
  let title: String
  let label: String
  let entries: [Entry]
  let packs: [Entry]
  let episodes: [Versions]
  let others: [Entry]
  static func group(_ rows: [Row], name: KeyPath<Row, String>, preferred: Int? = nil) -> [Self] {
    let parsed = rows.map { Entry(row: $0, info: SeriesInfo($0[keyPath: name])) }
    func key(_ e: Entry) -> Key { Key(name: e.info.key, seasons: e.info.seasons) }
    let grouped = Dictionary(grouping: parsed, by: key)
    var seen = Set<Key>()
    let sections = parsed.compactMap { first -> Self? in
      let id = key(first)
      guard seen.insert(id).inserted, let entries = grouped[id] else { return nil }
      let singles = Dictionary(grouping: entries.filter { $0.info.episode != nil }) {
        $0.info.episode!
      }
      return Self(
        id: id, title: first.info.title, label: first.info.seasonLabel, entries: entries,
        packs: entries.filter { $0.info.isPack },
        episodes: singles.keys.sorted().map { Versions(id: $0, entries: singles[$0] ?? []) },
        others: entries.filter { !$0.info.isPack && $0.info.episode == nil })
    }
    func rank(_ s: Self) -> Int {
      (preferred.map { s.id.seasons == [$0] } == true ? 0 : 2) + (s.packs.isEmpty ? 1 : 0)
    }
    return sections.sorted { rank($0) < rank($1) }
  }
}
