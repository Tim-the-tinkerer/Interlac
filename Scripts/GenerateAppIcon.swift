#!/usr/bin/env swift
import AppKit
import Foundation

// Interlac mark: navy field, gold capital bar + oval-with-diameter (g)
// and a small 1-ring. Small sizes collapse to the ring + bar.

let sizes: [(name: String, px: CGFloat)] = [
    ("icon_16x16", 16),
    ("icon_16x16@2x", 32),
    ("icon_32x32", 32),
    ("icon_32x32@2x", 64),
    ("icon_128x128", 128),
    ("icon_128x128@2x", 256),
    ("icon_256x256", 256),
    ("icon_256x256@2x", 512),
    ("icon_512x512", 512),
    ("icon_512x512@2x", 1024),
]

func drawIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let radius = size * 0.22

    let bg = NSBezierPath(roundedRect: rect.insetBy(dx: size * 0.02, dy: size * 0.02), xRadius: radius, yRadius: radius)
    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.16, green: 0.28, blue: 0.48, alpha: 1),
        NSColor(calibratedRed: 0.05, green: 0.09, blue: 0.18, alpha: 1),
    ])!
    gradient.draw(in: bg, angle: -80)

    let gold = NSColor(calibratedRed: 0.93, green: 0.78, blue: 0.32, alpha: 1)
    gold.setStroke()
    gold.setFill()

    let line = max(1.2, size * 0.055)

    if size >= 24 {
        // Capital bar
        let bar = NSBezierPath(roundedRect: NSRect(
            x: size * 0.20,
            y: size * 0.22,
            width: size * 0.10,
            height: size * 0.56
        ), xRadius: size * 0.03, yRadius: size * 0.03)
        bar.lineWidth = line
        bar.stroke()

        // Oval with vertical diameter (Interlac g)
        let oval = NSBezierPath(ovalIn: NSRect(
            x: size * 0.38,
            y: size * 0.24,
            width: size * 0.42,
            height: size * 0.52
        ))
        oval.lineWidth = line
        oval.stroke()

        let diameter = NSBezierPath()
        diameter.move(to: NSPoint(x: size * 0.59, y: size * 0.24))
        diameter.line(to: NSPoint(x: size * 0.59, y: size * 0.76))
        diameter.lineWidth = line
        diameter.lineCapStyle = .round
        diameter.stroke()
    } else {
        let ring = NSBezierPath(ovalIn: rect.insetBy(dx: size * 0.22, dy: size * 0.22))
        ring.lineWidth = max(1, size * 0.12)
        ring.stroke()
    }

    image.unlockFocus()
    return image
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("Assets")
let iconset = assets.appendingPathComponent("AppIcon.iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for item in sizes {
    let img = drawIcon(size: item.px)
    guard let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:])
    else {
        fputs("Failed to render \(item.name)\n", stderr)
        exit(1)
    }
    try png.write(to: iconset.appendingPathComponent("\(item.name).png"))
    print("Wrote \(item.name).png")
}

let master = drawIcon(size: 1024)
if let tiff = master.tiffRepresentation,
   let rep = NSBitmapImageRep(data: tiff),
   let png = rep.representation(using: .png, properties: [:]) {
    try png.write(to: assets.appendingPathComponent("AppIcon-1024.png"))
}

let icns = assets.appendingPathComponent("AppIcon.icns")
let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
try proc.run()
proc.waitUntilExit()
if proc.terminationStatus != 0 {
    fputs("iconutil failed\n", stderr)
    exit(1)
}
print("Created \(icns.path)")
