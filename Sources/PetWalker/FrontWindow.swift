import AppKit
import PetWalkerCore

enum FrontWindow {
    /// Reads the frontmost app's window geometry in AppKit screen coordinates.
    static func bounds() -> ScreenRect? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                        kCGNullWindowID) as? [[String: Any]] else { return nil }
        for window in windows {
            guard window[kCGWindowOwnerPID as String] as? Int32 == app.processIdentifier,
                  window[kCGWindowLayer as String] as? Int == 0,
                  let properties = window[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: properties as CFDictionary),
                  rect.width >= 120, rect.height >= 80 else { continue }
            let primaryHeight = CGDisplayBounds(CGMainDisplayID()).height
            return ScreenRect(x: rect.minX, y: primaryHeight - rect.maxY,
                              width: rect.width, height: rect.height)
        }
        return nil
    }
}
