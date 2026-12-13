import Foundation

enum SubtitleSwitch {
    static func next(_ active: String?, english: Bool) -> String {
        switch active {
        case "fr": return "ja"
        case "ja": return english ? "en" : "fr"
        default: return "fr"
        }
    }

    static func preview(_ active: String?) -> String? {
        switch active {
        case "fr": return "ja"
        case "ja": return "fr"
        default: return nil
        }
    }

    static func matchingIndex(video: String, candidates: [String]) -> Int? {
        guard !video.isEmpty else { return nil }
        let matches = candidates.indices.filter { candidates[$0] == video }
        return matches.count == 1 ? matches.first : nil
    }
}
