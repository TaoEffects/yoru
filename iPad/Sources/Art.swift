import ImageIO
import SwiftUI

actor ArtLoader {
  static let shared = ArtLoader()
  let session: URLSession
  let cache = NSCache<NSString, UIImage>()
  var pending: [String: Task<UIImage?, Never>] = [:]
  var searches: [String: Task<Anime?, Never>] = [:]
  init() {
    let config = URLSessionConfiguration.ephemeral
    config.urlCache = nil
    config.httpMaximumConnectionsPerHost = 4
    config.timeoutIntervalForRequest = 15
    session = URLSession(configuration: config)
    cache.totalCostLimit = 34 * 1024 * 1024
    cache.countLimit = 48
  }
  func clear() {
    cache.removeAllObjects()
    searches.removeAll()
  }
  func resolve(_ name: String) async -> Anime? {
    guard !name.isEmpty else { return nil }
    if let task = searches[name] { return await task.value }
    let task = Task<Anime?, Never> {
      do {
        struct Result: Decodable {
          struct Body: Decodable { let Media: Anime }
          let data: Body
        }
        var req = URLRequest(url: URL(string: "https://graphql.anilist.co")!, timeoutInterval: 10)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let query =
          "query ($name:String){ Media(search:$name,type:ANIME,isAdult:false){id idMal title{romaji english} coverImage{large medium} bannerImage episodes seasonYear genres}}"
        req.httpBody = try JSONSerialization.data(withJSONObject: [
          "query": query, "variables": ["name": String(name.prefix(125))],
        ])
        return try JSONDecoder().decode(Result.self, from: await HTTP.fetch(req)).data.Media
      } catch {
        YoruLog.event("art.lookup.failed", error)
        return nil
      }
    }
    searches[name] = task
    return await task.value
  }
  func fetch(_ link: String) async -> UIImage? {
    if let image = cache.object(forKey: link as NSString) { return image }
    if let task = pending[link] { return await task.value }
    guard let url = URL(string: link), url.scheme == "https", let host = url.host,
      host.hasSuffix(".anilist.co")
    else { return nil }
    let task = Task<UIImage?, Never> {
      do {
        var req = URLRequest(url: url)
        req.setValue("image/jpeg,image/png,image/webp,image/*;q=0.8", forHTTPHeaderField: "Accept")
        req.setValue("https://anilist.co/", forHTTPHeaderField: "Referer")
        let (bytes, response) = try await session.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200, bytes.count < 8_000_000,
          let src = CGImageSourceCreateWithData(bytes as CFData, nil)
        else {
          YoruLog.event("art.http.failed code=\(code) bytes=\(bytes.count)")
          return nil
        }
        let options: [CFString: Any] = [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: link.contains("/banner/") ? 1440 : 480,
          kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else {
          YoruLog.event("art.decode.failed")
          return nil
        }
        let image = UIImage(cgImage: cg)
        cache.setObject(image, forKey: link as NSString, cost: cg.bytesPerRow * cg.height)
        YoruLog.event("art.loaded \(cg.width)x\(cg.height)")
        return image
      } catch {
        YoruLog.event("art.fetch.failed", error)
        return nil
      }
    }
    pending[link] = task
    let image = await task.value
    pending[link] = nil
    return image
  }
}
struct Artwork: View {
  let link: String?
  let fallback: String?
  let series: String?
  let theme: YoruTheme
  @State var image: UIImage?
  @State var failed = false
  @Environment(\.accessibilityReduceMotion) var reduced

  @AppStorage("artRevision") var revision = 0
  var key: String { (link ?? series ?? "") + "#" + String(revision) }
  var body: some View {
    GeometryReader { g in
      ZStack {
        LinearGradient(
          colors: [theme.card, theme.glow.opacity(0.28)], startPoint: .topLeading,
          endPoint: .bottomTrailing)
        if let image {
          Image(uiImage: image).resizable().scaledToFill().transition(.opacity)
        } else {
          Image(systemName: failed ? "photo" : "moon.stars.fill").font(
            .system(size: min(48, g.size.height * 0.28))
          ).foregroundColor(theme.accent.opacity(0.60))
        }
      }.frame(width: g.size.width, height: g.size.height).clipped()
    }
    .task(id: key) {
      failed = false
      image = nil
      var urls = [link, fallback].compactMap { $0 }
      if urls.isEmpty, let series, let item = await ArtLoader.shared.resolve(series) {
        urls = [item.bannerImage, item.coverImage.large, item.coverImage.medium].compactMap { $0 }
      }
      for url in urls {
        if let loaded = await ArtLoader.shared.fetch(url) {
          if !Task.isCancelled {
            withAnimation(reduced ? nil : .easeOut(duration: 0.22)) { image = loaded }
          }
          return
        }
      }
      if !Task.isCancelled { failed = true }
    }
  }
}
