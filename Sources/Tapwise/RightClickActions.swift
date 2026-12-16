import AppKit
import TapwiseCore

/// Does the file work for Tapwise's Finder right-click menu. The sandboxed
/// extension can't change files, so it posts each click here.
final class RightClickActions {
    static let shared = RightClickActions()
    private let queue = DispatchQueue(label: "Tapwise.rightClick")
    /// Items marked with Cut, waiting for Paste Here.
    private var cutItems: [URL] = []

    func start() {
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(forName: .init(RCNames.request), object: nil, queue: .main) { [weak self] n in
            // Any local program can post this: decode strictly, act only on known actions.
            guard let s = n.object as? String, let req = RCRequest.decode(s) else { return }
            self?.handle(req)
        }
        // The extension holds clicks made while Tapwise was starting until it hears this.
        dnc.postNotificationName(.init(RCNames.ready), object: nil, userInfo: nil, deliverImmediately: true)
    }

    private func handle(_ req: RCRequest) {
        switch req.action {
        case .newFile, .newFolder:
            queue.async {
                let result = Result { try rcCreate(req) }
                DispatchQueue.main.async {
                    switch result {
                    case .success(let url): NSWorkspace.shared.activateFileViewerSelecting([url])
                    case .failure(let e): Self.alert("Couldn't create the item", e.localizedDescription)
                    }
                }
            }
        case .openIn:
            // Only apps the user added on the Right-Click page, looked up by id.
            guard let plan = rcOpenPlan(req, RCStore.load()) else { return }
            guard plan.app.pathExtension == "app", FileManager.default.fileExists(atPath: plan.app.path) else {
                Self.alert("Couldn\u{2019}t open the app", "\u{201C}\(plan.app.path)\u{201D} is gone. Remove it on Tapwise\u{2019}s Right-Click page or add it again.")
                return
            }
            NSWorkspace.shared.open(plan.urls, withApplicationAt: plan.app, configuration: NSWorkspace.OpenConfiguration()) { _, error in
                guard let error else { return }
                DispatchQueue.main.async { Self.alert("Couldn\u{2019}t open in \(plan.app.deletingPathExtension().lastPathComponent)", error.localizedDescription) }
            }
        case .cut, .paste:
            // Both come from a click in Finder's menu, so Finder is in front; refuse
            // otherwise, so another program can't use Tapwise to move files.
            guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" else { return }
            if req.action == .cut {
                setCut(req.items.map { URL(fileURLWithPath: $0) })
            } else {
                paste(into: URL(fileURLWithPath: req.target, isDirectory: true))
            }
        case .copyPath, .copyName:
            break  // done by the extension itself
        }
    }

    private func setCut(_ items: [URL]) {
        cutItems = items
        DistributedNotificationCenter.default().postNotificationName(
            .init(RCNames.cutChanged), object: String(items.count), userInfo: nil, deliverImmediately: true)
    }

    private func paste(into dir: URL) {
        let items = cutItems
        guard !items.isEmpty else { return }
        setCut([])
        queue.async {
            // Across drives this copies then deletes, so it can take a while: off the main thread.
            let r = rcMove(items, into: dir)
            DispatchQueue.main.async {
                if !r.moved.isEmpty { NSWorkspace.shared.activateFileViewerSelecting(r.moved) }
                guard !r.failed.isEmpty else { return }
                let lines = r.failed.prefix(5).map { "\u{2022} \($0.0.lastPathComponent): \($0.1.localizedDescription)" }
                Self.alert(r.failed.count == 1 ? "Couldn\u{2019}t move 1 item" : "Couldn\u{2019}t move \(r.failed.count) items",
                           lines.joined(separator: "\n") + (r.failed.count > 5 ? "\n\u{2026}" : ""))
            }
        }
    }

    private static func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }
}
