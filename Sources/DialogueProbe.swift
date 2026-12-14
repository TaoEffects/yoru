import Foundation

// A separate paused, silent mpv instance only inspects the local track list.
// An unreadable or ambiguous file is never a reason to query a provider.
enum DialogueProbe {
    static func needsJapanese(_ url: URL) -> Bool {
        guard url.isFileURL, Indexer.extensions.contains(url.pathExtension.lowercased()),
              (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
              let engine = mpv_create() else { return false }
        defer { mpv_terminate_destroy(engine) }
        let options = ["vo":"null", "ao":"null", "pause":"yes", "config":"no", "load-scripts":"no",
                       "sub-auto":"fuzzy", "ytdl":"no", "audio-file-auto":"no", "input-default-bindings":"no",
                       "access-references":"no", "demuxer-max-bytes":"2MiB", "cache":"no"]
        for (key, value) in options {
            guard mpv_set_option_string(engine, key, value) >= 0 else { return false }
        }
        guard mpv_initialize(engine) >= 0 else { return false }
        let args = ["loadfile", url.path].map { strdup($0) }
        defer { args.forEach { free($0) } }
        var pointers = args.map { $0.map { UnsafePointer<CChar>($0) } } + [nil]
        guard mpv_command(engine, &pointers) >= 0 else { return false }
        func read(_ key: String) -> String? {
            guard let ptr = mpv_get_property_string(engine, key) else { return nil }
            defer { mpv_free(ptr) }
            return String(cString: ptr)
        }
        let until = ProcessInfo.processInfo.systemUptime + 4
        while ProcessInfo.processInfo.systemUptime < until {
            let event = mpv_wait_event(engine, 0.1).pointee.event_id
            if event == MPV_EVENT_END_FILE || event == MPV_EVENT_SHUTDOWN { return false }
            guard event == MPV_EVENT_FILE_LOADED else { continue }
            guard let count = read("track-list/count").flatMap(Int.init), (1...200).contains(count) else { return false }
            var video = false
            for index in 0..<count {
                let key = "track-list/\(index)"
                if read(key + "/type") == "video" { video = true }
                guard read(key + "/type") == "sub" else { continue }
                let track = Track(id: index, kind: "sub", language: read(key + "/lang") ?? "",
                                  title: read(key + "/title") ?? "")
                if ["ja", "und", ""].contains(track.shortLanguage) { return false }
            }
            return video
        }
        return false
    }
}
