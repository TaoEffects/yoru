import Foundation

extension String {
  func capture(_ pattern: String) -> [String]? {
    guard let regex = try? NSRegularExpression(pattern: pattern),
      let result = regex.firstMatch(in: self, range: NSRange(startIndex..., in: self))
    else { return nil }
    return (0..<result.numberOfRanges).map {
      Range(result.range(at: $0), in: self).map { String(self[$0]) } ?? ""
    }
  }
  func replacingPattern(_ pattern: String, with text: String = "") -> String {
    replacingOccurrences(of: pattern, with: text, options: .regularExpression)
  }
}

struct ReleaseName {
  let title: String
  let group: String?
  let season: Int?
  let episode: Int?

  init(_ name: String) {
    let prefix = name.capture(#"^\[([^\]]+)\]\s*"#)
    group = prefix?[1]
    let stem = prefix.map { String(name.dropFirst($0[0].count)) } ?? name
    let base = stem.replacingPattern(#"(?i)(?:\.(?:mkv|mp4|avi|webm|mov|m4v|ts|srt|ass|ssa))$"#)
    if let match = base.capture(
      #"(?i)^(.+?)[ ._–-]+(?:S(\d{1,2})[ ._-]*)?(?:E|EP\.?\s*|Episode\s+)(\d{1,4})(?:v\d+)?\b"#)
    {
      title = Self.clean(match[1])
      season = Int(match[2])
      episode = Int(match[3])
    } else if let match = base.capture(#"(?i)^(.+?)[ ._–-]+(\d{1,2})x(\d{1,4})\b"#) {
      title = Self.clean(match[1])
      season = Int(match[2])
      episode = Int(match[3])
    } else if let match = base.capture(#"(?i)^(.+?)\s+[–-]\s*(\d{1,4})(?:v\d+)?(?:\b|$)"#) {
      let header = Self.clean(match[1])
      season = header.capture(#"(?i)(?:season |S)([0-9]+)"#).flatMap { Int($0[1]) }
      title = header
      episode = Int(match[2])
    } else if let match = base.capture(#"(?i)^(.+?)[ ._-]+S(\d{1,2})\b"#) {
      title = Self.clean(match[1])
      season = Int(match[2])
      episode = nil
    } else {
      title = Self.clean(base)
      season = nil
      episode = nil
    }
  }

  static func clean(_ raw: String) -> String {
    raw.replacingPattern(#"\[[^\]]*\]"#)
      .replacingPattern(#"(?i)\s*\([^)]*(?:1080p|720p|HEVC|AV1|x26[45]|Blu.ray)[^)]*\)"#)
      .replacingPattern(#"(?i)[. _-]+(?:2160p|1080p|720p|480p|WEB[- .]?DL|BluRay|HEVC|AV1)\b.*$"#)
      .replacingOccurrences(of: "_", with: " ")
      .replacingPattern(#"(?<=\w)\.(?=\w)"#, with: " ")
      .replacingPattern(#"^[\s-]+|[\s-]+$"#)
      .replacingPattern(#"\s+"#, with: " ")
  }
}

extension Episode {
  var release: ReleaseName { ReleaseName(url.lastPathComponent) }
  var seriesTitle: String { info.title }
  var caption: String {
    let item = info
    guard let n = item.episode else { return "" }
    return (item.seasons.first.map { "Saison \($0)  ·  " } ?? "") + "Épisode \(n)"
  }
  var shortTitle: String { caption.isEmpty ? seriesTitle : seriesTitle + "  ·  " + caption }
}

extension Episode {
  var isAV1: Bool {
    if let file = try? FileHandle(forReadingFrom: url) {
      defer { try? file.close() }
      if let data = try? file.read(upToCount: 131072) {
        if data.range(of: Data("V_AV1".utf8)) != nil { return true }
        if data.range(of: Data("V_MPEGH/ISO/HEVC".utf8)) != nil
          || data.range(of: Data("V_MPEG4/ISO/AVC".utf8)) != nil
        {
          return false
        }
        if data.range(of: Data("av01".utf8)) != nil { return true }
      }
    }
    return (title + " " + job.name).range(of: #"(?i)\bAV0?1\b"#, options: .regularExpression) != nil
  }
}
