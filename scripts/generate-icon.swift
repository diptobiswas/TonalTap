#!/usr/bin/env swift

import AppKit
import Foundation

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let iconset = root.appendingPathComponent("Resources/TonalTap.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func render(size: Int, name: String) throws {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    let scale = CGFloat(size) / 1024
    let inset = 70 * scale
    let base = NSBezierPath(roundedRect: NSRect(x: inset, y: inset, width: CGFloat(size) - inset * 2, height: CGFloat(size) - inset * 2), xRadius: 220 * scale, yRadius: 220 * scale)
    NSColor(red: 0.082, green: 0.094, blue: 0.133, alpha: 1).setFill()
    base.fill()

    let colors = [
        NSColor(red: 0.41, green: 0.36, blue: 1, alpha: 1),
        NSColor(red: 0.27, green: 0.56, blue: 1, alpha: 1),
        NSColor(red: 0.16, green: 0.80, blue: 0.74, alpha: 1),
        NSColor(red: 0.33, green: 0.88, blue: 0.52, alpha: 1),
        NSColor(red: 0.62, green: 0.91, blue: 0.35, alpha: 1),
    ]
    let heights: [CGFloat] = [230, 390, 560, 390, 230]
    let barWidth = 82 * scale
    let gap = 34 * scale
    let total = CGFloat(heights.count) * barWidth + CGFloat(heights.count - 1) * gap
    var x = (CGFloat(size) - total) / 2
    for (height, color) in zip(heights, colors) {
        let h = height * scale
        let bar = NSBezierPath(roundedRect: NSRect(x: x, y: (CGFloat(size) - h) / 2, width: barWidth, height: h), xRadius: barWidth / 2, yRadius: barWidth / 2)
        color.setFill()
        bar.fill()
        x += barWidth + gap
    }
    image.unlockFocus()

    guard let tiff = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff),
          let png = bitmap.representation(using: .png, properties: [:]) else {
        throw CocoaError(.fileWriteUnknown)
    }
    try png.write(to: iconset.appendingPathComponent(name))
}

for (size, name) in [
    (16, "icon_16x16.png"), (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"), (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"), (1024, "icon_512x512@2x.png"),
] {
    try render(size: size, name: name)
}
