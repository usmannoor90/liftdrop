import AppKit
import TapwiseCore

/// Does the file work for Tapwise's Finder right-click menu. The sandboxed
/// extension can't change files, so it posts each click here.
final class RightClickActions {
    static let shared = RightClickActions()
    private let queue = DispatchQueue(label: "Tapwise.rightClick")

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
        case .copyPath, .copyName:
            break  // done by the extension itself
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
