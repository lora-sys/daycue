import AppKit
import CoreGraphics

@MainActor
enum ScreenLayout {
    static func targetScreen() -> NSScreen? {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return nil }
        if let front = NSWorkspace.shared.frontmostApplication,
           let windowRect = frontWindowRect(pid: front.processIdentifier),
           let screen = screen(containingCGWindowRect: windowRect) {
            return screen
        }
        let mouse = NSEvent.mouseLocation
        if let screen = screens.first(where: { $0.frame.contains(mouse) }) {
            return screen
        }
        return NSScreen.main ?? screens.first
    }

    private static func frontWindowRect(pid: pid_t) -> CGRect? {
        guard let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        for info in infoList {
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? Int32, ownerPID == pid else { continue }
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            guard let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  bounds.width >= 120, bounds.height >= 80 else {
                continue
            }
            return bounds
        }
        return nil
    }

    private static func screen(containingCGWindowRect rect: CGRect) -> NSScreen? {
        guard let primary = NSScreen.screens.first else { return nil }
        let primaryHeight = primary.frame.height
        let cocoaRect = CGRect(
            x: rect.minX,
            y: primaryHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )
        let center = CGPoint(x: cocoaRect.midX, y: cocoaRect.midY)
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
            return screen
        }
        return NSScreen.screens.max { lhs, rhs in
            lhs.frame.intersection(cocoaRect).area < rhs.frame.intersection(cocoaRect).area
        }
    }
}

private extension CGRect {
    var area: CGFloat {
        isNull ? 0 : width * height
    }
}
