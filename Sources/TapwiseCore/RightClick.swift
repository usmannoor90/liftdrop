import Foundation

/// Finder right-click menu: the pieces shared by the Finder extension and the
/// app. See docs/superpowers/specs/2026-12-16-finder-right-click-design.md.

public enum RCAction: String, Codable, CaseIterable, CodingKeyRepresentable {
    case newFile, newFolder, copyPath, copyName
}

/// The switches. Stored as JSON at `RCNames.settingsPath`, which the sandboxed
/// extension may read.
public struct RCSettings: Codable, Equatable {
    public var enabled: Bool
    public var actions: [RCAction: Bool]

    public static let `default` = RCSettings(enabled: false, actions: [:])

    public init(enabled: Bool, actions: [RCAction: Bool]) {
        self.enabled = enabled
        self.actions = actions
    }

    public func isOn(_ a: RCAction) -> Bool { enabled && actions[a, default: true] }

    // A file written by an older or newer Tapwise may lack keys or carry
    // unknown actions: fall back to defaults instead of failing.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        let raw = try c.decodeIfPresent([String: Bool].self, forKey: .actions) ?? [:]
        actions = Dictionary(uniqueKeysWithValues: raw.compactMap { k, v in RCAction(rawValue: k).map { ($0, v) } })
    }
}

public enum RCFileType: String, Codable, CaseIterable {
    case txt, rtf, md, html, css, js, py, swift, sh

    /// What a new file starts with: empty, except Rich Text, which needs a
    /// header for TextEdit to open it as RTF.
    public var initialContents: Data {
        self == .rtf ? Data(#"{\rtf1\ansi\deff0 }"#.utf8) : Data()
    }
}

/// The headed sections of the New File submenu, in menu order.
public enum RCFileGroup: CaseIterable {
    case text, code

    public var title: String {
        switch self {
        case .text: return "Text Documents"
        case .code: return "Programming & Development"
        }
    }

    public var types: [RCFileType] {
        switch self {
        case .text: return [.txt, .rtf, .md]
        case .code: return [.html, .css, .js, .py, .swift, .sh]
        }
    }
}

/// One click in the Finder menu, sent from the extension to the app as a
/// distributed notification's `object` string (the sandbox forbids `userInfo`).
public struct RCRequest: Codable, Equatable {
    public static let maxItems = 1000

    public var action: RCAction
    public var target: String
    public var items: [String]
    public var option: String?

    public init(action: RCAction, target: String, items: [String], option: String?) {
        self.action = action
        self.target = target
        self.items = items
        self.option = option
    }

    /// nil when there are too many items to send.
    public func encoded() -> String? {
        guard items.count <= Self.maxItems, let d = try? JSONEncoder().encode(self) else { return nil }
        return String(data: d, encoding: .utf8)
    }

    public static func decode(_ s: String) -> RCRequest? {
        guard let r = try? JSONDecoder().decode(RCRequest.self, from: Data(s.utf8)), r.items.count <= maxItems else { return nil }
        return r
    }
}

public enum RCNames {
    public static let request = "io.github.usmannoor90.Tapwise.rc.request"
    public static let ready = "io.github.usmannoor90.Tapwise.rc.ready"
    public static let settingsChanged = "io.github.usmannoor90.Tapwise.rc.settingsChanged"
    /// Relative to the user's real home folder (not the extension's container).
    public static let settingsPath = "Library/Application Support/Tapwise/right-click.json"
    public static let extensionID = "io.github.usmannoor90.Tapwise.FinderExtension"
    public static let appID = "io.github.usmannoor90.Tapwise"
}

/// Finder-style free name: "base.ext", then "base 2.ext", "base 3.ext"…
public func rcUniqueURL(in dir: URL, base: String, ext: String?, exists: (URL) -> Bool) -> URL {
    func url(_ n: Int) -> URL {
        let name = n == 1 ? base : "\(base) \(n)"
        return dir.appendingPathComponent(ext.map { "\(name).\($0)" } ?? name)
    }
    var n = 1
    while exists(url(n)) { n += 1 }
    return url(n)
}

public enum RCError: LocalizedError {
    case notAFolder(String), unsupported
    public var errorDescription: String? {
        switch self {
        case .notAFolder(let p): return "\u{201C}\(p)\u{201D} is not a folder that exists."
        case .unsupported: return "Tapwise can't do that here."
        }
    }
}

/// New File / New Folder: an empty item with a free Finder-style name in the
/// request's folder. Never replaces anything.
public func rcCreate(_ req: RCRequest, fm: FileManager = .default) throws -> URL {
    var isDir: ObjCBool = false
    guard fm.fileExists(atPath: req.target, isDirectory: &isDir), isDir.boolValue else { throw RCError.notAFolder(req.target) }
    let dir = URL(fileURLWithPath: req.target, isDirectory: true)
    let exists = { (u: URL) in fm.fileExists(atPath: u.path) }
    switch req.action {
    case .newFile:
        guard let t = req.option.flatMap(RCFileType.init(rawValue:)) else { throw RCError.unsupported }
        let url = rcUniqueURL(in: dir, base: "untitled", ext: t.rawValue, exists: exists)
        // withoutOverwriting: if something appeared since the name was picked, fail instead of replacing it.
        try t.initialContents.write(to: url, options: .withoutOverwriting)
        return url
    case .newFolder:
        let url = rcUniqueURL(in: dir, base: "untitled folder", ext: nil, exists: exists)
        try fm.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    default:
        throw RCError.unsupported
    }
}

/// Reads `pluginkit -m -i <id>`: "+" on, "-" or blank off, nil when the
/// extension isn't registered (Tapwise not in a real folder yet).
public func rcPluginkitIsOn(_ output: String) -> Bool? {
    guard let line = output.split(separator: "\n").first(where: { $0.contains(RCNames.extensionID) }) else { return nil }
    return line.first == "+"
}

/// Windows-style form of a path: backslashes, and a drive's name as its letter
/// ("/Volumes/USB/a" -> "USB:\a").
public func rcWindowsPath(_ posix: String) -> String {
    let parts = posix.split(separator: "/").map(String.init)
    if parts.count >= 2, parts[0] == "Volumes" {
        return parts[1] + ":\\" + parts.dropFirst(2).joined(separator: "\\")
    }
    return "\\" + parts.joined(separator: "\\")
}
