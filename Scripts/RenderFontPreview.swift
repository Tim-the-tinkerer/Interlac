#!/usr/bin/env swift
import AppKit
import CoreText
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)

func register(_ name: String) {
    let url = root.appendingPathComponent("Fonts/\(name)")
    var err: Unmanaged<CFError>?
    if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &err) {
        fputs("could not register \(url.path)\n", stderr)
        exit(1)
    }
}

register("Interlac.ttf")
register("InterlacUnicode.ttf")

func fontNamed(_ name: String, size: CGFloat) -> NSFont {
    guard let font = NSFont(name: name, size: size) else {
        fputs("NSFont(name: \(name)) failed\n", stderr)
        exit(1)
    }
    return font
}

func render(family: String, label: String, extra: String? = nil, dest: String) {
    let display = fontNamed(family, size: 56)
    let caption = NSFont.systemFont(ofSize: 18, weight: .medium)
    let sample = extra ?? "The United Planets\nABCDEFGHIJKLMNOPQRSTUVWXYZ\nabcdefghijklmnopqrstuvwxyz\n0123456789 !?.,-()"

    let text = NSMutableAttributedString()
    text.append(NSAttributedString(string: label + "\n", attributes: [
        .font: caption,
        .foregroundColor: NSColor.darkGray,
    ]))
    text.append(NSAttributedString(string: sample, attributes: [
        .font: display,
        .foregroundColor: NSColor.black,
    ]))

    let size = text.boundingRect(
        with: NSSize(width: 1400, height: 2400),
        options: [.usesLineFragmentOrigin, .usesFontLeading]
    ).integral
    let canvas = NSSize(width: max(size.width + 48, 400), height: size.height + 48)
    let image = NSImage(size: canvas)
    image.lockFocus()
    NSColor.white.setFill()
    NSBezierPath(rect: NSRect(origin: .zero, size: canvas)).fill()
    text.draw(
        with: NSRect(x: 24, y: 24, width: canvas.width - 48, height: canvas.height - 48),
        options: [.usesLineFragmentOrigin, .usesFontLeading]
    )
    image.unlockFocus()

    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:])
    else {
        fputs("render failed for \(family)\n", stderr)
        exit(1)
    }
    let out = root.appendingPathComponent(dest)
    try! png.write(to: out)
    print("wrote \(out.path) using \(display.fontName) \(display.pointSize)pt")
}

render(
    family: "Interlac",
    label: "Interlac Regular — official comic glyphs",
    dest: "Fonts/preview-official.png"
)
render(
    family: "Interlac Unicode",
    label: "Interlac Unicode — type English, get ʔ ⊤ Ǝ │ …",
    dest: "Fonts/preview-unicode-look.png"
)
render(
    family: "Interlac",
    label: "Interlac Regular",
    dest: "Fonts/Interlac-preview.png"
)
render(
    family: "Interlac Unicode",
    label: "Interlac Unicode",
    dest: "Fonts/InterlacUnicode-preview.png"
)
