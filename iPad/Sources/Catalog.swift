import CryptoKit
import Foundation

struct TorrentResult: Identifiable, Equatable {
  var id: String
  var title: String
  var torrent: URL
  var seeds: Int
  var size: String
  var bytes: Double
  var trusted: Bool
  var heavy: Bool { title.match("(?i)AV1|265|HEVC|10.?bit|Hi10") != nil }
  var score: Int {
    let t = title.lowercased()
    return (heavy ? -80 : 0) + (t.contains("720p") ? 50 : t.contains("1080p") ? 25 : 0)
      + (t.contains("vostfr") || t.contains("multi") ? 12 : 0) + min(20, seeds)
  }
}
struct Notice: LocalizedError {
  let message: String
  init(_ text: String) { message = text }
  var errorDescription: String? { message }
}
extension String {
  var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
  func match(_ re: String) -> Range<String.Index>? { range(of: re, options: .regularExpression) }
}
enum Indexer {
  static let extensions: Set<String> = ["mp4", "mkv", "mov", "avi", "m4v", "webm", "ts"]
}
enum SubtitleService { static let types: Set<String> = ["ass", "ssa", "srt", "vtt"] }
enum HTTP {
  static func fetch(_ req: URLRequest) async throws -> Data {
    let (d, r) = try await URLSession.shared.data(for: req)
    guard let h = r as? HTTPURLResponse, h.statusCode == 200 else {
      throw Notice("Serveur indisponible (HTTP \((r as? HTTPURLResponse)?.statusCode ?? 0)).")
    }
    guard d.count < 8_000_000 else { throw Notice("Réponse trop volumineuse.") }
    return d
  }
  static func data(_ url: URL) async throws -> Data {
    try await fetch(URLRequest(url: url, timeoutInterval: 18))
  }
}
private final class Feed: NSObject, XMLParserDelegate {
  var results: [TorrentResult] = []
  private var item: [String: String]?
  private var characters = ""
  func parser(
    _ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
    qualifiedName: String?, attributes: [String: String]
  ) {
    if elementName == "item" { item = [:] }
    characters = ""
  }
  func parser(_ parser: XMLParser, foundCharacters string: String) { characters += string }
  func parser(
    _ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?
  ) {
    if name != "item" {
      item?[name] = characters.trimmed
      return
    }
    defer { item = nil }
    guard let item, let id = item["nyaa:infoHash"], id.match(#"^[a-fA-F0-9]{40}$"#) != nil,
      let title = item["title"], let link = item["link"], let url = URL(string: link),
      url.scheme == "https", url.host == "nyaa.si",
      url.path.match(#"^/download/\d+\.torrent$"#) != nil
    else { return }
    let size = item["nyaa:size"] ?? ""
    let quantity = Double(size.split(separator: " ").first ?? "") ?? 0
    let multiplier: Double =
      size.contains("TiB")
      ? pow(1024, 4)
      : size.contains("GiB") ? pow(1024, 3) : size.contains("MiB") ? pow(1024, 2) : 1024
    results.append(
      TorrentResult(
        id: id.lowercased(), title: title, torrent: url,
        seeds: Int(item["nyaa:seeders"] ?? "") ?? 0,
        size: size, bytes: quantity * multiplier, trusted: item["nyaa:trusted"] == "Yes"))
  }
}

struct TorrentFile: Identifiable {
  var id: Int
  var path: String
  var bytes: Int64
  var isVideo: Bool {
    Indexer.extensions.contains(URL(fileURLWithPath: path).pathExtension.lowercased())
  }
}
struct TorrentPreview {
  var data: Data
  var files: [TorrentFile]

  func bytes(selected: Set<Int>? = nil) -> Int64 {
    files.reduce(Int64(0)) { sum, file in
      if let selected, !selected.contains(file.id) { return sum }
      let added = sum.addingReportingOverflow(file.bytes)
      return added.overflow ? Int64.max : added.partialValue
    }
  }
}

private struct Bencode {
  indirect enum Value {
    case bytes(Data)
    case int(Int64)
    case list([Value])
    case dictionary([String: Value])
    var string: String? {
      if case .bytes(let bytes) = self { return String(data: bytes, encoding: .utf8) }
      return nil
    }
    var int: Int64? {
      if case .int(let value) = self { return value }
      return nil
    }
    var list: [Value]? {
      if case .list(let value) = self { return value }
      return nil
    }
    subscript(_ key: String) -> Value? {
      if case .dictionary(let values) = self { return values[key] }
      return nil
    }
  }

  let bytes: [UInt8]
  var index = 0
  var infoRange: Range<Int>?
  let invalid = Notice("Métadonnées du torrent non valides.")

  mutating func read(_ depth: Int = 0) throws -> Value {
    guard depth < 40, index < bytes.count else { throw invalid }
    switch bytes[index] {
    case 100:
      index += 1
      var fields: [String: Value] = [:]
      while try !end() {
        guard let key = try read(depth + 1).string, fields[key] == nil else { throw invalid }
        let start = index
        fields[key] = try read(depth + 1)
        if depth == 0, key == "info" { infoRange = start..<index }
      }
      return .dictionary(fields)
    case 108:
      index += 1
      var items: [Value] = []
      while try !end() {
        guard items.count < 20000 else { throw invalid }
        items.append(try read(depth + 1))
      }
      return .list(items)
    case 105:
      index += 1
      let number = try token(until: 101)
      guard let value = Int64(number) else { throw invalid }
      return .int(value)
    case 48...57:
      let number = try token(until: 58)
      guard let size = Int(number), size >= 0, size <= bytes.count - index else { throw invalid }
      defer { index += size }
      return .bytes(Data(bytes[index..<index + size]))
    default: throw invalid
    }
  }

  private mutating func token(until marker: UInt8) throws -> String {
    let start = index
    while index < bytes.count, index - start <= 22, bytes[index] != marker { index += 1 }
    guard index < bytes.count, bytes[index] == marker else { throw invalid }
    defer { index += 1 }
    return String(decoding: bytes[start..<index], as: UTF8.self)
  }

  private mutating func end() throws -> Bool {
    guard index < bytes.count else { throw invalid }
    guard bytes[index] == 101 else { return false }
    index += 1
    return true
  }
}

enum TorrentSearch {
  static func parse(_ data: Data) throws -> [TorrentResult] {
    let feed = Feed()
    let parser = XMLParser(data: data)
    parser.shouldResolveExternalEntities = false
    parser.delegate = feed
    guard parser.parse() else { throw Notice("Flux Nyaa illisible.") }
    return feed.results
  }
  static func search(_ query: String, accounts: [String], light: Bool) async throws
    -> [TorrentResult]
  {
    var items: [String: TorrentResult] = [:]
    var errors: [Error] = []
    await withTaskGroup(of: Result<[TorrentResult], Error>.self) { group in
      for source in accounts {
        group.addTask {
          var c = URLComponents(string: "https://nyaa.si/")!
          c.queryItems = ["page": "rss", "q": query, "c": "1_0", "f": "0", "u": source].map {
            URLQueryItem(name: $0.key, value: $0.value)
          }
          do { return .success(try parse(await HTTP.data(c.url!))) } catch {
            return .failure(error)
          }
        }
      }
      for await r in group {
        switch r {
        case .success(let hits): for h in hits { items[h.id] = h }
        case .failure(let e): errors.append(e)
        }
      }
    }
    if items.isEmpty, let error = errors.first { throw error }
    return items.values.sorted {
      if ($0.seeds > 0) != ($1.seeds > 0) { return $0.seeds > 0 }
      if light && $0.score != $1.score { return $0.score > $1.score }
      return $0.seeds > $1.seeds
    }
  }
  static func preview(_ item: TorrentResult) async throws -> TorrentPreview {
    guard !item.torrent.isFileURL else {
      throw Notice("Le fichier torrent local n’est plus disponible.")
    }
    let data = try await HTTP.data(item.torrent)
    return try decode(data, expectedHash: item.id).preview
  }

  static func local(_ url: URL) throws -> (TorrentResult, TorrentPreview) {
    let file = try FileHandle(forReadingFrom: url)
    defer { try? file.close() }
    let limit = 4_000_000
    guard let data = try file.read(upToCount: limit + 1), data.count <= limit else {
      throw Notice("Fichier torrent trop volumineux.")
    }
    let result = try decode(data, expectedHash: nil)
    let total = result.preview.bytes()
    let size = ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    return (
      TorrentResult(
        id: result.hash, title: result.name, torrent: url, seeds: 0, size: size,
        bytes: Double(total), trusted: false), result.preview
    )
  }

  private static func decode(_ data: Data, expectedHash: String?) throws -> (
    preview: TorrentPreview, hash: String, name: String
  ) {
    var reader = Bencode(bytes: Array(data))
    let root = try reader.read()
    guard let info = root["info"], let range = reader.infoRange, reader.index == data.count else {
      throw reader.invalid
    }
    let hash = Insecure.SHA1.hash(data: Data(data[range])).map { String(format: "%02x", $0) }
      .joined()
    guard expectedHash == nil || hash == expectedHash else {
      throw Notice("L’empreinte du torrent diffère du résultat Nyaa.")
    }
    let scanned: [(String, Int64)]
    func safe(_ components: [String]) -> Bool {
      !components.isEmpty
        && components.allSatisfy {
          !$0.isEmpty && $0 != "." && $0 != ".."
            && !($0.contains("/") || $0.contains("\\") || $0.contains("\0"))
        }
    }
    guard let rootName = (info["name.utf-8"] ?? info["name"])?.string, safe([rootName]) else {
      throw reader.invalid
    }
    if let list = info["files"]?.list {
      scanned = try list.map { record in
        guard let components = (record["path.utf-8"] ?? record["path"])?.list,
          let count = record["length"]?.int, count >= 0,
          record["attr"]?.string?.contains("l") != true
        else { throw reader.invalid }
        let parts = components.compactMap(\.string)
        guard parts.count == components.count, safe(parts) else { throw reader.invalid }
        return (parts.joined(separator: "/"), count)
      }
    } else {
      guard let name = (info["name.utf-8"] ?? info["name"])?.string,
        safe([name]), let length = info["length"]?.int, length >= 0
      else { throw reader.invalid }
      scanned = [(name, length)]
    }
    let files = scanned.enumerated().map {
      TorrentFile(id: $0.offset, path: $0.element.0, bytes: $0.element.1)
    }
    let allowed = Indexer.extensions.union(SubtitleService.types).union([
      "txt", "nfo", "ttf", "otf", "jpg", "jpeg", "png", "webp",
    ])
    let blocked = files.filter {
      !allowed.contains(URL(fileURLWithPath: $0.path).pathExtension.lowercased())
    }
    guard blocked.isEmpty else {
      throw Notice(
        "Ce torrent contient des fichiers inattendus : \(blocked.prefix(3).map(\.path).joined(separator: ", "))."
      )
    }
    guard files.contains(where: \.isVideo) else {
      throw Notice("Aucune vidéo trouvée dans ce torrent.")
    }
    return (TorrentPreview(data: data, files: files), hash, rootName)
  }
}

struct Anime: Codable, Identifiable {
  struct Title: Codable {
    let romaji: String
    let english: String?
  }
  struct Cover: Codable {
    let large: String?
    let medium: String?
  }
  let id: Int, idMal: Int?, title: Title, coverImage: Cover, bannerImage: String?, episodes: Int?,
    seasonYear: Int?, genres: [String]
  var name: String { title.english ?? title.romaji }
  static func trending() async throws -> [Anime] {
    struct Response: Decodable {
      struct Body: Decodable {
        struct PageData: Decodable { let media: [Anime] }
        let Page: PageData
      }
      let data: Body
    }
    var req = URLRequest(url: URL(string: "https://graphql.anilist.co")!, timeoutInterval: 12)
    req.httpMethod = "POST"
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    req.httpBody = try JSONSerialization.data(withJSONObject: [
      "query":
        "{ Page(perPage:16){ media(type:ANIME,isAdult:false,sort:TRENDING_DESC,format:TV){id idMal title{romaji english} coverImage{large medium} bannerImage episodes seasonYear genres}}}"
    ])
    return try JSONDecoder().decode(Response.self, from: await HTTP.fetch(req)).data.Page.media
  }
}

enum PadSubtitles {
  static func language(_ name: String) -> String {
    let n = name.folding(
      options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr"))
    for (tag, re) in [
      ("FR", #"french|francais|\b(fra|fre|fr|vostfr)\b"#),
      ("JP", #"japan|japon|日本|\b(ja|jpn|jp)\b"#), ("EN", #"english|anglais|\b(en|eng)\b"#),
      ("ES", #"spanish|espagnol|espanol"#), ("DE", #"german|allemand|deutsch"#),
    ] {
      if n.range(of: re, options: .regularExpression) != nil { return tag }
    }
    return "ST"
  }

  static func partial(_ name: String) -> Bool {
    name.range(of: "(?i)signs|forced|forc[eé]|songs|pancartes|panneaux|karaoke|commentary", options: .regularExpression) != nil
  }

  static func alternate(_ tracks: [(id: Int32, name: String)], active: Int32) -> Int32? {
    let source = tracks.first { $0.id == active }.map { language($0.name) }
    let target = source == "FR" ? "JP" : "FR"
    return tracks.first {
      $0.id >= 0 && $0.id != active && language($0.name) == target && !partial($0.name)
    }?.id
  }
}
