import Foundation

@main struct Test {
  static func main() async throws {
    let tracks: [(Int32, String)] = [(1, "Français"), (2, "JP Signs"), (3, "日本語"), (4, "EN")]
    precondition(PadSubtitles.alternate(tracks, active: 1) == 3)
    precondition(PadSubtitles.alternate(tracks, active: 3) == 1)
    precondition(PadSubtitles.alternate(Array(tracks.prefix(2)), active: 1) == nil)
    precondition(PadSubtitles.alternate(tracks, active: -1) == 1)
    let names: [(String, String, Int?, Int?)] = [
      ("[Judas] Title - S01E02 [1080p][HEVC x265 10bit][Multi-Subs].mkv", "Title", 1, 2),
      (
        "[Trix] Class de 2-banme S01E12 [WEBRip 1080p AV1 Opus] (VOSTFR).mkv", "Class de 2-banme",
        1, 12
      ),
      ("[Ironclad] Test.Show.S02E07.WEB.1080p.AV1.mkv", "Test Show", 2, 7),
      ("[SubsPlease] One Piece - 1079 (720p) [ABDC].mkv", "One Piece", nil, 1079),
      ("Test_Story_2x04.mkv", "Test Story", 2, 4),
    ]
    for (filename, name, season, episode) in names {
      let r = ReleaseName(filename)
      guard r.title == name && r.season == season && r.episode == episode else {
        throw Notice("Parsing failed: " + r.title)
      }
    }
    print("PASS five release titles, episodes and seasons")
    let showName = "Class de 2-banme ni Kawaii Onnanoko to Tomodachi ni Natta"
    let downloads = [
      "[Trix] \(showName) S01 v2 (Batch) [WEBRip 1080p AV1 Opus] (Multi Subs, VOSTFR) | English title",
      "[Judas] \(showName) (Season 01) [1080p][HEVC x265 10bit][Multi-Subs] (Batch)",
      "[Judas] \(showName) - S01E10 [1080p]",
      "[Judas] \(showName) - S01E02 [1080p]",
      "[Trix] \(showName) S01E02 [720p]",
      "[Trix] \(showName) S02E03",
      "[Group] Un film [1080p]",
      "[Other] Test S01E01-E12 [1080p]",
    ].enumerated().map { index, title in
      Job(id: String(index), name: title, selection: [0], count: 1, folder: "f\(index)", art: nil)
    }
    let sections = DownloadSection.group(downloads, name: \.name)
    precondition(sections.count == 4 && sections.flatMap(\.entries).count == 8)
    precondition(sections[0].packs.count == 2 && sections[0].title == showName)
    precondition(
      sections[0].episodes.map(\.id) == [2, 10] && sections[0].episodes.first?.entries.count == 2)
    precondition(sections[1].packs.first?.row.id == "7")
    precondition(
      DownloadSection.group(downloads, name: \.name, preferred: 2).first?.id.seasons == [2])
    func clip(_ i: Int, _ file: String? = nil) -> Episode {
      let path = (file ?? downloads[i].name) + ".mkv"
      return Episode(job: downloads[i], path: path, url: URL(fileURLWithPath: path))
    }
    let sample = [clip(2), clip(3), clip(4), clip(5), clip(0, "03"), clip(1, "S01E04"), clip(6)]
    let library = LibraryShow.group(sample)
    precondition(library.count == 2 && library[0].seasons.count == 2 && library[0].items.count == 6)
    let queue = library[0].playlist(start: clip(4))
    precondition(queue.map(\.info.episode) == [2, 3, 4, 10, 3] && queue.first == clip(4))
    print(
      "PASS screenshot title, packs, episodes, alternate versions, seasons, film, selected playlist"
    )
    let markers = Credit.chapters(
      [("Prologue", 0), ("02. OP1", 62), ("A", 152), ("ED", 1280), ("Après", 1370)], duration: 1420)
    precondition(
      markers == [
        Credit(kind: .op, start: 62, end: 152), Credit(kind: .ed, start: 1280, end: 1370),
      ])
    precondition(
      markers[0].contains(62) && !markers[0].contains(151.95) && !markers[1].contains(1380))
    precondition(
      Credit.chapters([("Credits", 0), ("intro", 10), ("ending", 500)], duration: 507).isEmpty)
    let response =
      #"{"results":[{"interval":{"startTime":0,"endTime":91},"skipType":"op","episodeLength":1420},{"interval":{"startTime":1280,"endTime":1410},"skipType":"ed","episodeLength":1401},{"interval":{"startTime":1300,"endTime":1500},"skipType":"ed","episodeLength":1420}]}"#
    let network = try Credit.decode(Data(response.utf8), duration: 1420)
    precondition(network.count == 1 && Credit.merge(markers, network) == markers)
    precondition(Credit.merge([markers[1]], network) == network + [markers[1]])
    print("PASS OP/ED, post-credits, duration mismatch, invalid intervals and local priority")
    func gesture(_ x: CGFloat, _ dx: CGFloat = 1) -> SideDrag? {
      SideDrag(x: x, width: 1024, dx: dx, dy: 25, brightness: 0.3, volume: 0.8)
    }
    precondition(
      gesture(25)!.left && !gesture(900)!.left && gesture(490) == nil && gesture(5, 55) == nil)
    precondition(
      gesture(25)!.level(dy: 800, height: 768) == 0.03
        && gesture(900)!.level(dy: 800, height: 768) == 0)
    precondition(gesture(25)!.level(dy: -800, height: 768) == 1)
    print("PASS side drag direction, dead zone, brightness and volume limits")
    let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let base = dir.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: base) }
    try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
    let fixture = Job(
      id: "fixture", name: "Test", selection: [0], count: 1, folder: "Test", art: nil)
    for (codec, expected) in [
      ("V_AV1", true), ("av01", true), ("V_MPEG4/ISO/AVC", false), ("V_MPEGH/ISO/HEVC", false),
    ] {
      let clip = base.appendingPathComponent("Episode.mkv")
      try Data(("header" + codec + "payload").utf8).write(to: clip)
      let e = Episode(job: fixture, path: "Episode.mkv", url: clip)
      precondition(e.isAV1 == expected)
    }
    print("PASS renderer selection using AV1, AVC, HEVC header markers")
    let available = (768.0 - 1024.0 * 9.0 / 16.0) / 2.0
    precondition(available >= 54 + 4 + 32 + 3 && available >= 34 + 2 + 48 + 5 + 1 + 3)
    print("PASS geometry budget for 16:9 on 1024 × 768")
    let (row, p) = try TorrentSearch.local(dir.appendingPathComponent("demo.torrent"))
    let seed = Engine(root: base.appendingPathComponent("seed"), isolated: true)
    let root = base.appendingPathComponent("Documents/YoruPad")
    let blocked = base.appendingPathComponent("Application Support")
    try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(
      at: blocked, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o500])
    defer {
      try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: blocked.path)
    }
    let bad = blocked.appendingPathComponent("YoruPad")
    let unavailable = Engine(root: bad, isolated: true)
    let failed = await unavailable.report()
    precondition(!failed.verified && failed.error != nil)
    let client = Engine(root: root, isolated: true)
    let check = await client.report()
    precondition(check.path == root.path && check.verified && check.free != nil)
    print("PASS denied folder + Documents write/read/delete + capacity")
    try await seed.restore()
    try await seed.add(row, p, [0, 1, 2], art: nil)
    let j = try await seed.snapshot().jobs[0]
    await seed.close()
    let content = base.appendingPathComponent("seed/" + j.folder + "/Media/Demo")
    try FileManager.default.createDirectory(at: content, withIntermediateDirectories: true)
    for i in 0..<3 {
      try FileManager.default.copyItem(
        at: dir.appendingPathComponent("demo.mkv"),
        to: content.appendingPathComponent("Episode\(i).mkv"))
    }
    try? FileManager.default.removeItem(
      at: base.appendingPathComponent("seed/" + j.folder + "/resume"))
    let host = Engine(root: base.appendingPathComponent("seed"), isolated: true)
    try await host.restore()
    try await client.restore()
    try await client.add(row, p, [0, 2], art: nil)
    try await client.toggle(client.snapshot().jobs[0])
    await client.close()
    let c = Engine(root: root, isolated: true)
    try await c.restore()
    let restored = try await c.snapshot().jobs[0]
    precondition(restored.paused)
    try await c.toggle(restored)
    for i in 0..<40 {
      try await Task.sleep(nanoseconds: 500_000_000)
      let s = try await c.snapshot()
      if s.episodes.count == 2 && s.active.isEmpty {
        for e in s.episodes {
          let correct =
            try Data(contentsOf: e.url) == Data(contentsOf: dir.appendingPathComponent("demo.mkv"))
          precondition(correct && !e.title.contains("1"))
        }
        await c.close()
        let c = Engine(root: root, isolated: true)
        try await c.restore()
        let reopened = try await c.snapshot()
        precondition(reopened.episodes.count == 2)
        print("PASS library restored after restart")
        try await c.delete(restored, path: s.episodes[0].path)
        let one = try await c.snapshot()
        precondition(
          one.episodes.count == 1
            && FileManager.default.fileExists(atPath: one.episodes[0].url.path))
        try await c.delete(restored, path: one.episodes[0].path)
        let empty = try await c.snapshot()
        precondition(empty.jobs.isEmpty)
        print(
          "PASS peer transfer, selection, pause, restore, byte comparison, individual + last deletion"
        )
        await c.close()
        await host.close()
        return
      }
      if i % 4 == 0 {
        print(s.states)
        try await c.peer(row.id, host.port())
      }
    }
    throw Notice("FAIL timeout")
  }
}
