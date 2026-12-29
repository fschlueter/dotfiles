// Prints the bounding rectangle "x,y,w,h" (points, global coordinates) of all visible sketchybar
// windows: the bar, its items and any open popup. Used by barshot.sh.
// Run: swift bar_rect.swift
import CoreGraphics
import Foundation

var ids = [CGDirectDisplayID](repeating: 0, count: 16)
var count: UInt32 = 0
CGGetActiveDisplayList(16, &ids, &count)
let displays = ids.prefix(Int(count)).map { CGDisplayBounds($0) }
func area(_ r: CGRect) -> CGFloat { r.isNull ? 0 : r.width * r.height }

let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []

var union = CGRect.null
for window in info {
    guard window[kCGWindowOwnerName as String] as? String == "sketchybar",
          let dict = window[kCGWindowBounds as String] as? NSDictionary,
          let bounds = CGRect(dictionaryRepresentation: dict) else { continue }
    // hidden items are parked far off screen; the bar overhangs the edges, maybe onto the next display
    let visible = displays.map { bounds.intersection($0) }.max { area($0) < area($1) } ?? .null
    if area(visible) > 0 { union = union.union(visible) }
}

guard !union.isNull else {
    FileHandle.standardError.write("bar_rect: no visible sketchybar window\n".data(using: .utf8)!)
    exit(1)
}
print("\(Int(union.minX)),\(Int(union.minY)),\(Int(union.width.rounded(.up))),\(Int(union.height.rounded(.up)))")
