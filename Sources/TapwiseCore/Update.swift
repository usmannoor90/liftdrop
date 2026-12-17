import Foundation

/// A newer release the app can install.
public struct UpdateOffer: Equatable {
    public let version: String
    public let zip: URL
    public let notes: String
    public let page: URL
}

private func numbers(_ v: String) -> [Int]? {
    let parts = v.trimmingCharacters(in: CharacterSet(charactersIn: "vV")).split(separator: ".").map { Int($0) }
    guard !parts.isEmpty, !parts.contains(nil) else { return nil }
    return parts.compactMap { $0 }
}

/// True when `a` is a later version than `b`. A version that isn't numbers
/// (like "dev") is never older or newer, so development builds don't update.
public func updateIsNewer(_ a: String, than b: String) -> Bool {
    guard let x = numbers(a), let y = numbers(b) else { return false }
    for i in 0..<max(x.count, y.count) {
        let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
        if l != r { return l > r }
    }
    return false
}

/// Reads GitHub's "latest release" answer. Offers it only when it is newer
/// and has the app zip on GitHub over HTTPS.
public func updateOffer(fromRelease json: Data, current: String, asset: String = "TouchSnap.zip") -> UpdateOffer? {
    struct Asset: Decodable { let name: String; let browser_download_url: URL }
    struct Release: Decodable { let tag_name: String; let body: String?; let html_url: URL; let assets: [Asset] }
    guard let r = try? JSONDecoder().decode(Release.self, from: json),
          updateIsNewer(r.tag_name, than: current),
          let zip = r.assets.first(where: { $0.name == asset })?.browser_download_url,
          zip.scheme == "https", let host = zip.host,
          host == "github.com" || host.hasSuffix(".githubusercontent.com")
    else { return nil }
    let version = r.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
    return UpdateOffer(version: version, zip: zip, notes: r.body ?? "", page: r.html_url)
}
