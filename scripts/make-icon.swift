#!/usr/bin/env swift
import AppKit
import CoreGraphics
import CoreText
import Foundation

// Renders the Hardcover Split-Spine macOS app icon for LambdaBook
// (Tiro-inspired Prussian slate cloth spine + warm fine-paper cover + bold serif λ)
// and compiles resources/AppIcon.icns via iconutil.

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let resourcesDir = root.appendingPathComponent("resources")
let pngURL = resourcesDir.appendingPathComponent("app-icon.png")
let iconsetURL = resourcesDir.appendingPathComponent("AppIcon.iconset")
let icnsURL = resourcesDir.appendingPathComponent("AppIcon.icns")

func renderIcon(size: Int) -> NSBitmapImageRep {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: s, height: s)

    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.setAllowsFontSmoothing(true)

    let inset = s * 0.088
    let tile = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = tile.width * 0.225
    let path = NSBezierPath(roundedRect: tile, xRadius: corner, yRadius: corner)

    // Soft ambient shadow
    ctx.saveGState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(srgbRed: 0.04, green: 0.05, blue: 0.08, alpha: 0.30)
    shadow.shadowOffset = NSSize(width: 0, height: -s * 0.018)
    shadow.shadowBlurRadius = s * 0.032
    shadow.set()
    NSColor(srgbRed: 0.97, green: 0.96, blue: 0.94, alpha: 1).setFill()
    path.fill()
    ctx.restoreGState()

    ctx.saveGState()
    path.addClip()
    let cs = CGColorSpaceCreateDeviceRGB()

    // Warm fine-paper cover
    let paperGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(colorSpace: cs, components: [0.992, 0.986, 0.972, 1])!,
            CGColor(colorSpace: cs, components: [0.942, 0.933, 0.912, 1])!,
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        paperGrad,
        start: CGPoint(x: tile.midX, y: tile.maxY),
        end: CGPoint(x: tile.midX, y: tile.minY),
        options: []
    )

    // Prussian slate cloth spine on left (24% width)
    let spineW = tile.width * 0.24
    let spineRect = CGRect(x: tile.minX, y: tile.minY, width: spineW, height: tile.height)
    let spineGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(colorSpace: cs, components: [0.165, 0.205, 0.290, 1])!,
            CGColor(colorSpace: cs, components: [0.105, 0.135, 0.205, 1])!,
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.saveGState()
    ctx.clip(to: spineRect)
    ctx.drawLinearGradient(
        spineGrad,
        start: CGPoint(x: spineRect.minX, y: spineRect.maxY),
        end: CGPoint(x: spineRect.maxX, y: spineRect.minY),
        options: []
    )
    ctx.restoreGState()

    // Crisp book-hinge groove beside spine
    NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.18).setFill()
    CGRect(x: spineRect.maxX, y: tile.minY, width: max(1, s * 0.005), height: tile.height).fill()
    NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.58).setFill()
    CGRect(x: spineRect.maxX + max(1, s * 0.005), y: tile.minY, width: max(1, s * 0.004), height: tile.height).fill()

    // Two subtle gold-parchment binding bands on spine
    NSColor(srgbRed: 0.95, green: 0.93, blue: 0.88, alpha: 0.24).setFill()
    for yFrac in [0.22, 0.78] as [CGFloat] {
        CGRect(x: spineRect.minX, y: tile.minY + tile.height * yFrac, width: spineW, height: max(1, s * 0.0085)).fill()
    }
    ctx.restoreGState()

    // Subtle outer rim
    NSColor(srgbRed: 0.10, green: 0.12, blue: 0.16, alpha: 0.16).setStroke()
    path.lineWidth = max(1, s * 0.003)
    path.stroke()

    // Clean Avenir Next Bold λ centered on the paper cover (right of spine)
    let coverMidX = spineRect.maxX + (tile.maxX - spineRect.maxX) * 0.50
    let fontSize = tile.width * 0.62
    let font: NSFont =
        NSFont(name: "AvenirNext-DemiBold", size: fontSize)
        ?? NSFont.boldSystemFont(ofSize: fontSize)

    let ink = NSColor(srgbRed: 0.105, green: 0.135, blue: 0.205, alpha: 1.0)
    let attr = NSAttributedString(string: "λ", attributes: [
        .font: font,
        .foregroundColor: ink,
    ])
    let line = CTLineCreateWithAttributedString(attr)
    let b = CTLineGetImageBounds(line, ctx)
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: coverMidX - b.midX, y: tile.midY - b.midY + tile.height * 0.01)
    CTLineDraw(line, ctx)

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let master = renderIcon(size: 1024)
if let pngData = master.representation(using: .png, properties: [:]) {
    try pngData.write(to: pngURL)
}

try? FileManager.default.removeItem(at: iconsetURL)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (filename, px) in specs {
    let rep = renderIcon(size: px)
    if let data = rep.representation(using: .png, properties: [:]) {
        try data.write(to: iconsetURL.appendingPathComponent(filename))
    }
}

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetURL.path, "-o", icnsURL.path]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(1)
}
try? FileManager.default.removeItem(at: iconsetURL)
print("Generated \(icnsURL.path) and \(pngURL.path)")
