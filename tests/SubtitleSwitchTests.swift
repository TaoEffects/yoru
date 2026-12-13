import Foundation

@main struct SubtitleSwitchTests {
    static func main() {
        precondition(SubtitleSwitch.next("fr", english: false) == "ja")
        precondition(SubtitleSwitch.next("ja", english: false) == "fr")
        precondition(SubtitleSwitch.next("ja", english: true) == "en")
        precondition(SubtitleSwitch.next("en", english: true) == "fr")
        precondition(SubtitleSwitch.next(nil, english: false) == "fr")
        precondition(SubtitleSwitch.preview("fr") == "ja")
        precondition(SubtitleSwitch.preview("ja") == "fr")
        precondition(SubtitleSwitch.preview(nil) == nil)
        precondition(SubtitleSwitch.preview("en") == nil)
        precondition(SubtitleSwitch.matchingIndex(video: "show02", candidates: ["show01","show02"]) == 1)
        precondition(SubtitleSwitch.matchingIndex(video: "show02", candidates: ["show02","show02"]) == nil)
        precondition(SubtitleSwitch.matchingIndex(video: "show02", candidates: ["show03"]) == nil)
        precondition(SubtitleSwitch.matchingIndex(video: "", candidates: [""]) == nil)
        print("PASS FR/JP, optional EN, preview and unique file selection")
    }
}
