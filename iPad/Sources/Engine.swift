import Foundation

#if os(iOS)
  import os
#endif
enum YoruLog {
  static func event(_ label: String, _ error: Error? = nil) {
    #if os(iOS)
      let logger = Logger(subsystem: "fr.taoeffects.yoru.air2", category: "Development")
      let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
      if let error {
        let e = error as NSError
        let cause = e.userInfo[NSUnderlyingErrorKey] as? NSError
        let detail = "\(e.domain)/\(e.code) underlying=\(cause?.domain ?? "-")/\(cause?.code ?? 0)"
        logger.error(
          "YoruDev build=\(version,privacy:.public) \(label,privacy:.public) \(detail,privacy:.public)"
        )
      } else {
        logger.notice("YoruDev build=\(version,privacy:.public) \(label,privacy:.public)")
      }
    #endif
  }
}

func sizeText(_ n: Int64) -> String {
  ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
}
struct Job: Codable, Identifiable, Equatable {
  let id: String, name: String, selection: [Int32], count: Int, folder: String, art: String?
  var paused = false
  var completed: [String]? = nil
}
struct Status: Decodable {
  let hash: String, state: String, progress: Double, dlspeed: Int64, num_seeds: Int,
    details: String?
  var label: String {
    switch state {
    case "error": return details ?? "Erreur"
    case "paused": return "En pause"
    case "checking": return "Vérification"
    case "stalled": return "Recherche de pairs"
    case "complete": return "Finalisation"
    default: return "\(sizeText(dlspeed))/s  ·  \(num_seeds) sources"
    }
  }
}
struct Episode: Identifiable, Equatable {
  let job: Job, path: String, url: URL
  var id: String { job.folder + "/" + path }
  var title: String { url.deletingPathExtension().lastPathComponent }
}
struct Snapshot {
  var jobs: [Job] = [], episodes: [Episode] = [], states: [String: Status] = [:]
  var active: [Job] { jobs.filter { $0.completed == nil } }
}
struct StorageReport {
  var path = ""
  var free: Int64?
  var total: Int64?
  var error: String?
  var verified = false
}

actor Engine {
  private var root: URL
  private let isolated: Bool
  private var scoped: URL?
  private var ready = false
  private var ptr: UnsafeMutableRawPointer?
  private var jobs: [Job] = []
  private let fm = FileManager.default
  private let bookmarkKey = "yoru.selectedDirectory.v1"
  private var lastStates: [String: String] = [:]
  init(root: URL? = nil, isolated: Bool = false) {
    self.isolated = isolated
    let documents =
      FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true).appendingPathComponent(
        "Documents", isDirectory: true)
    self.root = root ?? documents.appendingPathComponent("YoruPad", isDirectory: true)
  }
  private func storageFailure(_ error: Error) -> Notice {
    let code = (error as NSError).code
    YoruLog.event("storage.failed", error)
    return Notice(
      "Écriture impossible dans " + root.deletingLastPathComponent().lastPathComponent
        + "/YoruPad (" + String(code) + "). Choisis un dossier local dans Réglages → Stockage.")
  }
  private func probe(_ folder: URL) throws {
    try fm.createDirectory(
      at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let info = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
    guard info.isDirectory == true, info.isSymbolicLink != true else {
      throw Notice("Dossier incompatible.")
    }
    _ = try fm.contentsOfDirectory(atPath: folder.path)
    let test = folder.appendingPathComponent(".test-" + UUID().uuidString, isDirectory: true)
    try fm.createDirectory(at: test, withIntermediateDirectories: false)
    defer { if fm.fileExists(atPath: test.path) { try? fm.removeItem(at: test) } }
    let sample = test.appendingPathComponent("job.json")
    let data = Data(UUID().uuidString.utf8)
    try data.write(to: sample, options: .atomic)
    guard try Data(contentsOf: sample) == data else {
      throw Notice("Échec du contrôle de lecture.")
    }
    try fm.removeItem(at: test)
  }
  private func prepare() throws {
    if ready { return }
    #if os(iOS)
      if !isolated {
        if let bookmark = UserDefaults.standard.data(forKey: bookmarkKey) {
          var stale = false
          let folder = try URL(
            resolvingBookmarkData: bookmark, options: .withoutUI, relativeTo: nil,
            bookmarkDataIsStale: &stale)
          try useFolder(folder)
          return
        }
      }
    #endif
    try probe(root)
    ready = true
    YoruLog.event("storage.documents.verified")
  }
  #if os(iOS)
    func useFolder(_ folder: URL) throws {
      guard jobs.isEmpty else {
        throw Notice("La bibliothèque doit être vide pour changer de dossier.")
      }
      let access = folder.startAccessingSecurityScopedResource()
      do {
        guard folder.isFileURL,
          try folder.resourceValues(forKeys: [.isUbiquitousItemKey]).isUbiquitousItem != true
        else { throw Notice("Choisis un dossier local dans Sur mon iPad.") }
        let destination = folder.appendingPathComponent("YoruPad", isDirectory: true)
        try probe(destination)
        let data = try folder.bookmarkData(
          options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
        UserDefaults.standard.set(data, forKey: bookmarkKey)
        scoped?.stopAccessingSecurityScopedResource()
        scoped = access ? folder : nil
        YoruLog.event("storage.selected.verified")
        root = destination
        ready = true
      } catch {
        if access { folder.stopAccessingSecurityScopedResource() }
        throw error
      }
    }
  #endif
  private func capacity() -> (Int64?, Int64?) {
    let a = try? fm.attributesOfFileSystem(forPath: root.path)
    let v = try? root.resourceValues(forKeys: [
      .volumeAvailableCapacityKey, .volumeTotalCapacityKey,
    ])
    return (
      (a?[.systemFreeSize] as? NSNumber)?.int64Value ?? v?.volumeAvailableCapacity.map(Int64.init),
      (a?[.systemSize] as? NSNumber)?.int64Value ?? v?.volumeTotalCapacity.map(Int64.init)
    )
  }
  func report() -> StorageReport {
    do {
      try prepare()
      try probe(root)
      let (free, total) = capacity()
      return StorageReport(path: root.path, free: free, total: total, verified: true)
    } catch {
      return StorageReport(path: root.path, error: storageFailure(error).localizedDescription)
    }
  }
  private func engine() throws -> UnsafeMutableRawPointer {
    if ptr == nil { ptr = yoru_torrent_create(isolated ? 1 : 0) }
    guard let ptr else { throw Notice("Moteur torrent indisponible.") }
    return ptr
  }
  private func dir(_ j: Job) -> URL { root.appendingPathComponent(j.folder) }
  private func content(_ j: Job) -> URL { dir(j).appendingPathComponent("Media") }
  private func validMedia(_ path: String, in j: Job) -> Bool {
    let parts = path.split(separator: "/", omittingEmptySubsequences: false)
    guard !parts.isEmpty,
      parts.allSatisfy({ !$0.isEmpty && $0 != ".." && $0 != "." && !$0.contains("\0") }),
      Indexer.extensions.contains(URL(fileURLWithPath: path).pathExtension.lowercased())
    else { return false }
    let base = content(j)
    let target = base.appendingPathComponent(path)
    return target.resolvingSymlinksInPath().path.hasPrefix(
      dir(j).resolvingSymlinksInPath().path + "/Media/")
      && (try? target.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
  }
  private func save(_ j: Job) throws {
    try JSONEncoder().encode(j).write(
      to: dir(j).appendingPathComponent("job.json"), options: .atomic)
  }
  private func check(_ err: UnsafeMutablePointer<CChar>?) throws {
    if let err {
      defer { free(err) }
      throw Notice(String(cString: err))
    }
  }
  private func read<T: Decodable>(_ p: UnsafeMutablePointer<CChar>?) throws -> [T] {
    guard let p else { throw Notice("Lecture du transfert impossible.") }
    defer { free(p) }
    return try JSONDecoder().decode([T].self, from: Data(bytes: p, count: strlen(p)))
  }
  private func attach(_ j: Job) throws {
    let handle = try engine()
    let bytes = [UInt8](try Data(contentsOf: dir(j).appendingPathComponent("source.torrent")))
    let resume = dir(j).appendingPathComponent("resume")
    let prior = [UInt8]((try? Data(contentsOf: resume)) ?? Data())
    try check(
      yoru_torrent_add(
        handle, bytes, bytes.count, prior, prior.count, j.name, j.id, content(j).path, resume.path,
        j.selection, j.selection.count, j.count, j.paused ? 1 : 0))
  }
  func restore() throws {
    try prepare()
    var base = root
    var v = URLResourceValues()
    v.isExcludedFromBackup = true
    try? base.setResourceValues(v)
    YoruLog.event("storage.restore")
    var failed: [String] = []
    for folder in try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
    where UUID(uuidString: folder.lastPathComponent) != nil {
      do {
        guard (try folder.resourceValues(forKeys: [.isSymbolicLinkKey])).isSymbolicLink != true
        else { continue }
        let j = try JSONDecoder().decode(
          Job.self, from: Data(contentsOf: folder.appendingPathComponent("job.json")))
        guard j.folder == folder.lastPathComponent, !jobs.contains(where: { $0.folder == j.folder })
        else { continue }
        guard j.id.match("^[a-f0-9]{40}$") != nil, j.count > 0, j.count <= 20000,
          !j.selection.isEmpty, j.selection.allSatisfy({ $0 >= 0 && Int($0) < j.count }),
          (try content(j).resourceValues(forKeys: [.isSymbolicLinkKey])).isSymbolicLink != true,
          j.completed?.allSatisfy({ validMedia($0, in: j) }) ?? true
        else { throw Notice("Dossier incomplet ou modifié.") }
        if j.completed == nil { try attach(j) }
        jobs.append(j)
      } catch { failed.append(error.localizedDescription) }
    }
    if let first = failed.first { throw Notice("Reprise impossible • " + first) }
  }
  func add(_ row: TorrentResult, _ preview: TorrentPreview, _ selected: Set<Int>, art: String?)
    throws
  {
    guard !selected.isEmpty, !jobs.contains(where: { $0.id == row.id && $0.completed == nil })
    else { throw Notice("Transfert déjà en cours ou sélection vide.") }
    let bytes = preview.bytes(selected: selected)
    do {
      try prepare()
      try probe(root)
    } catch { throw storageFailure(error) }
    if let free = capacity().0, bytes >= free - 200_000_000 {
      throw Notice("Espace insuffisant. Il reste " + sizeText(free) + ".")
    }
    let j = Job(
      id: row.id, name: row.title, selection: selected.sorted().map { Int32($0) },
      count: preview.files.count, folder: UUID().uuidString, art: art)
    try fm.createDirectory(at: content(j), withIntermediateDirectories: true)
    do {
      try preview.data.write(to: dir(j).appendingPathComponent("source.torrent"), options: .atomic)
      try save(j)
      try attach(j)
      jobs.insert(j, at: 0)
      YoruLog.event("transfer.added")
    } catch {
      try? fm.removeItem(at: dir(j))
      throw error
    }
  }
  func toggle(_ j: Job) throws {
    guard let i = jobs.firstIndex(where: { $0.folder == j.folder && $0.completed == nil }) else {
      return
    }
    try check(yoru_torrent_action(try engine(), j.id, jobs[i].paused ? 1 : 0))
    jobs[i].paused.toggle()
    try save(jobs[i])
  }
  func checkpoint() { if let ptr { yoru_torrent_save(ptr) } }
  func delete(_ j: Job, path: String? = nil) throws {
    guard let i = jobs.firstIndex(where: { $0.folder == j.folder }) else { return }
    let current = jobs[i]
    if let path {
      guard var list = current.completed, let k = list.firstIndex(of: path) else { return }
      guard validMedia(path, in: current) else { throw Notice("Vidéo déplacée ou inaccessible.") }
      if list.count > 1 {
        try fm.removeItem(at: content(current).appendingPathComponent(path))
        list.remove(at: k)
        jobs[i].completed = list
        try save(jobs[i])
        return
      }
    }
    if current.completed == nil, let ptr { yoru_torrent_remove(ptr, current.id) }
    try fm.removeItem(at: dir(current))
    jobs.remove(at: i)
    YoruLog.event("transfer.removed")
  }
  func snapshot() throws -> Snapshot {
    var s = Snapshot()
    if let ptr, jobs.contains(where: { $0.completed == nil }) {
      let statuses: [Status] = try read(yoru_torrent_status(ptr))
      for status in statuses {
        if lastStates[status.hash] != status.state {
          lastStates[status.hash] = status.state
          YoruLog.event("transfer." + status.state)
        }
        s.states[status.hash] = status
        guard status.state != "checking", status.state != "error", status.progress > 0,
          let i = jobs.firstIndex(where: { $0.id == status.hash && $0.completed == nil })
        else { continue }
        struct FileEntry: Decodable { let name: String, priority: Int, progress: Double }
        let rows: [FileEntry] = try read(yoru_torrent_files(ptr, status.hash))
        var j = jobs[i]
        let paths = rows.filter {
          $0.priority > 0 && ($0.progress >= 1 || status.state == "complete")
            && Indexer.extensions.contains(URL(fileURLWithPath: $0.name).pathExtension.lowercased())
        }.map(\.name)
        guard !paths.isEmpty,
          paths.allSatisfy({
            !$0.hasPrefix("/") && !$0.split(separator: "/").contains("..")
              && fm.fileExists(atPath: content(j).appendingPathComponent($0).path)
          })
        else { continue }
        j.completed = paths.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        if status.state != "complete" {
          for path in j.completed ?? [] {
            s.episodes.append(
              Episode(job: jobs[i], path: path, url: content(j).appendingPathComponent(path)))
          }
          continue
        }
        try save(j)
        jobs[i] = j
        yoru_torrent_remove(ptr, j.id)
      }
    }
    s.jobs = jobs
    for j in jobs {
      for path in j.completed ?? [] {
        s.episodes.append(Episode(job: j, path: path, url: content(j).appendingPathComponent(path)))
      }
    }
    return s
  }
  #if TEST
    func port() throws -> UInt16 { yoru_torrent_port(try engine()) }
    func peer(_ hash: String, _ port: UInt16) throws {
      try check(yoru_torrent_peer(try engine(), hash, "127.0.0.1", port))
    }
    func close() {
      if let ptr { yoru_torrent_destroy(ptr) }
      ptr = nil
    }
  #endif
}
