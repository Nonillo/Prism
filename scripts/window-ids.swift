// Prints the on-screen windows owned by one process:
// "<id>\t<width>x<height>\t<title>\t<x>,<y>" (points, top-left origin).
// Used by make-screenshots.sh so captures only ever target Prism's own windows.
import CoreGraphics
import Foundation

guard CommandLine.arguments.count == 2, let pid = Int32(CommandLine.arguments[1]) else {
    FileHandle.standardError.write("usage: window-ids <pid>\n".data(using: .utf8)!)
    exit(2)
}
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
for info in list where (info[kCGWindowOwnerPID as String] as? Int32) == pid {
    guard let id = info[kCGWindowNumber as String] as? Int,
          let bounds = info[kCGWindowBounds as String] as? [String: Double],
          (info[kCGWindowLayer as String] as? Int ?? 0) >= 0 else { continue }
    let title = info[kCGWindowName as String] as? String ?? ""
    print("\(id)\t\(Int(bounds["Width"] ?? 0))x\(Int(bounds["Height"] ?? 0))\t\(title)\t\(Int(bounds["X"] ?? 0)),\(Int(bounds["Y"] ?? 0))")
}
