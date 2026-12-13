import Foundation

struct Credit: Equatable, Codable {
  enum Kind: String, Codable { case op, ed }
  let kind: Kind
  let start: Double
  let end: Double
  func valid(for duration: Double) -> Bool {
    start >= 0 && end <= duration && (8...300).contains(end - start)
  }
  func contains(_ position: Double) -> Bool { start <= position && position < end - 0.35 }
  static func chapters(_ points: [(String, Double)], duration: Double) -> [Self] {
    let list = points.sorted { $0.1 < $1.1 }
    return list.enumerated().compactMap { i, point in
      let name = point.0.trimmed.lowercased()
      guard
        let match = name.capture(
          #"^(?:\d+[ .:-]+)?(opening|op\d*|intro(?:duction)?|ending|ed\d*|outro|(?:(?:end|closing) )?credits|générique (?:de début|de fin))(?:\b|$)"#
        )
      else { return nil }
      if match[1].contains("credits"), point.1 < duration * 0.6 { return nil }
      let intro = match[1].match(#"^(op|intro|générique de début)"#) != nil
      let end = i + 1 < list.count ? list[i + 1].1 : duration
      let marker = Self(kind: intro ? .op : .ed, start: point.1, end: end)
      return marker.valid(for: duration) ? marker : nil
    }
  }
  static func decode(_ data: Data, duration: Double) throws -> [Self] {
    struct Response: Decodable {
      struct Entry: Decodable {
        struct Interval: Decodable { let startTime: Double, endTime: Double }
        let interval: Interval, skipType: String, episodeLength: Double
      }
      let results: [Entry]?
    }
    let entries = try JSONDecoder().decode(Response.self, from: data).results ?? []
    return entries.compactMap { e in
      guard let kind = Kind(rawValue: e.skipType), abs(e.episodeLength - duration) < 2 else {
        return nil
      }
      let marker = Self(kind: kind, start: e.interval.startTime, end: e.interval.endTime)
      return marker.valid(for: duration) ? marker : nil
    }
  }
  static func fetch(mal: Int, episode: Int, duration: Double) async throws -> [Self] {
    let url = URL(
      string:
        "https://api.aniskip.com/v2/skip-times/\(mal)/\(episode)?episodeLength=0&types=op&types=ed")!
    return try decode(await HTTP.data(url), duration: duration)
  }
  static func merge(_ preferred: [Self], _ fallback: [Self]) -> [Self] {
    var result = preferred
    for marker in fallback
    where !result.contains(where: {
      $0.kind == marker.kind || ($0.start < marker.end && $0.end > marker.start)
    }) { result.append(marker) }
    return result.sorted { $0.start < $1.start }
  }
}

struct SideDrag {
  let left: Bool
  let initial: CGFloat
  init?(x: CGFloat, width: CGFloat, dx: CGFloat, dy: CGFloat, brightness: CGFloat, volume: CGFloat)
  {
    guard width > 0, abs(dy) > 10, abs(dy) > abs(dx) * 1.4, x < width * 0.33 || x > width * 0.67
    else { return nil }
    left = x < width * 0.5
    initial = left ? brightness : volume
  }
  func level(dy: CGFloat, height: CGFloat) -> CGFloat {
    max(left ? 0.03 : 0, min(1, initial - dy / max(height * 0.65, 150)))
  }
}
