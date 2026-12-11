import AppKit

enum ChatGPTWatch {
    /// Official ChatGPT uses `com.openai.chat`. This machine's ChatGPT.app reports `com.openai.codex`.
    static let bundleIDs: Set<String> = ["com.openai.chat", "com.openai.codex"]

    static func frontProcess() -> NSRunningApplication? {
        let apps = NSWorkspace.shared.runningApplications
        if let match = apps.first(where: { app in
            guard let bundleID = app.bundleIdentifier else { return false }
            return bundleIDs.contains(bundleID)
        }) {
            return match
        }
        return apps.first { $0.localizedName == "ChatGPT" }
    }

    static func isRunning() -> Bool {
        frontProcess() != nil
    }

    /// `codex://launch` asks ChatGPT to show its main window and take focus.
    static func openCodex() {
        guard let url = URL(string: "codex://launch") else { return }
        if NSWorkspace.shared.open(url) { return }
        guard let app = frontProcess() else { return }
        app.unhide()
        app.activate(options: [.activateAllWindows])
    }
}
