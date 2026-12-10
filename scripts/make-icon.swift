#!/usr/bin/env swift
import AppKit
import Foundation

// Renders a crisp macOS native AppIcon.icns for Cue, or converts a custom image (--image <path>)
// with optional macOS squircle padding mask (omit mask with --raw).

struct Config {
    var outputPath: String = ""
    var imagePath: String? = nil
    var rawImage: Bool = false
}

func parseArgs() -> Config {
    var cfg = Config()
    let args = Array(CommandLine.arguments.dropFirst())
    var i = 0
    while i < args.count {
        let arg = args[i]
        if arg == "--image", i + 1 < args.count {
            cfg.imagePath = args[i + 1]
            i += 2
        } else if arg == "--raw" {
            cfg.rawImage = true
            i += 1
        } else if cfg.outputPath.isEmpty {
            cfg.outputPath = arg
            i += 1
        } else {
            i += 1
        }
    }
    if cfg.outputPath.isEmpty {
        fputs("Usage: make-icon.swift <output.icns> [--image <path>] [--raw]\n", stderr)
        exit(2)
    }
    return cfg
}

func squirclePath(in rect: CGRect, radius: CGFloat) -> CGPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).cgPathCompatible
}

extension NSBezierPath {
    var cgPathCompatible: CGPath {
        let path = CGMutablePath()
        var points = [CGPoint](repeating: .zero, count: 3)
        for i in 0..<elementCount {
            switch element(at: i, associatedPoints: &points) {
            case .moveTo:
                path.move(to: points[0])
            case .lineTo:
                path.addLine(to: points[0])
            case .curveTo, .cubicCurveTo:
                path.addCurve(to: points[2], control1: points[0], control2: points[1])
            case .quadraticCurveTo:
                path.addQuadCurve(to: points[1], control: points[0])
            case .closePath:
                path.closeSubpath()
            @unknown default:
                break
            }
        }
        return path
    }
}

func renderDefaultIcon(size: Int) -> NSBitmapImageRep {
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
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }
    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let inset = s * 0.095
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = cardRect.width * 0.225
    let outerPath = squirclePath(in: cardRect, radius: radius)

    // Soft ambient shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.022), blur: s * 0.055, color: NSColor(calibratedWhite: 0.0, alpha: 0.24).cgColor)
    ctx.addPath(outerPath)
    ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.97, blue: 0.99, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Porcelain-graphite Apple-native glass surface gradient
    ctx.saveGState()
    ctx.addPath(outerPath)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(calibratedRed: 0.985, green: 0.990, blue: 1.000, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.915, green: 0.935, blue: 0.968, alpha: 1.0).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: cardRect.midX, y: cardRect.maxY),
            end: CGPoint(x: cardRect.midX, y: cardRect.minY),
            options: []
        )
    }

    // Subtle top specular sheen
    let sheenRect = CGRect(x: cardRect.minX, y: cardRect.midY, width: cardRect.width, height: cardRect.height * 0.5)
    let sheenColors = [
        NSColor(calibratedWhite: 1.0, alpha: 0.65).cgColor,
        NSColor(calibratedWhite: 1.0, alpha: 0.0).cgColor
    ] as CFArray
    if let sheen = CGGradient(colorsSpace: colorSpace, colors: sheenColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            sheen,
            start: CGPoint(x: sheenRect.midX, y: sheenRect.maxY),
            end: CGPoint(x: sheenRect.midX, y: sheenRect.minY),
            options: []
        )
    }

    // Refined inner index-card glyph: subtle dark slate card stack + crisp Cue prompt lines + Apple Blue dot
    let innerW = cardRect.width * 0.60
    let innerH = cardRect.height * 0.48
    let innerRect = CGRect(
        x: cardRect.midX - innerW / 2,
        y: cardRect.midY - innerH / 2 - s * 0.015,
        width: innerW,
        height: innerH
    )

    // Back subtle ghost slip (gives index-card / prompt-slip depth)
    let backRect = CGRect(
        x: innerRect.minX + innerW * 0.07,
        y: innerRect.minY + innerH * 0.16,
        width: innerW * 0.86,
        height: innerH * 0.96
    )
    let backPath = squirclePath(in: backRect, radius: innerW * 0.14)
    ctx.addPath(backPath)
    ctx.setFillColor(NSColor(calibratedRed: 0.16, green: 0.21, blue: 0.30, alpha: 0.12).cgColor)
    ctx.fillPath()

    // Front deep graphite card
    let frontPath = squirclePath(in: innerRect, radius: innerW * 0.15)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.035, color: NSColor(calibratedWhite: 0.0, alpha: 0.18).cgColor)
    ctx.addPath(frontPath)
    ctx.setFillColor(NSColor(calibratedRed: 0.11, green: 0.13, blue: 0.17, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(frontPath)
    ctx.clip()
    let frontColors = [
        NSColor(calibratedRed: 0.18, green: 0.20, blue: 0.26, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.10, green: 0.12, blue: 0.16, alpha: 1.0).cgColor
    ] as CFArray
    if let fGrad = CGGradient(colorsSpace: colorSpace, colors: frontColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            fGrad,
            start: CGPoint(x: innerRect.midX, y: innerRect.maxY),
            end: CGPoint(x: innerRect.midX, y: innerRect.minY),
            options: []
        )
    }

    // Crisp prompt lines inside the card + signature Apple Blue cue dot
    let padX = innerRect.width * 0.16
    let lineH = max(2.0, innerRect.height * 0.115)
    let dotR = lineH * 0.62

    // Accent dot (top-left of card)
    let dotCenter = CGPoint(x: innerRect.minX + padX + dotR, y: innerRect.maxY - innerRect.height * 0.31)
    ctx.setFillColor(NSColor(calibratedRed: 0.05, green: 0.50, blue: 1.0, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: CGRect(x: dotCenter.x - dotR, y: dotCenter.y - dotR, width: dotR * 2, height: dotR * 2))

    // Top bar next to dot
    let bar1X = dotCenter.x + dotR + innerRect.width * 0.08
    let bar1W = innerRect.maxX - padX - bar1X
    let bar1Rect = CGRect(x: bar1X, y: dotCenter.y - lineH / 2, width: bar1W, height: lineH)
    ctx.addPath(squirclePath(in: bar1Rect, radius: lineH / 2))
    ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.92).cgColor)
    ctx.fillPath()

    // Middle bar
    let bar2Y = innerRect.midY - lineH * 0.65
    let bar2Rect = CGRect(x: innerRect.minX + padX, y: bar2Y, width: innerRect.width - padX * 2, height: lineH)
    ctx.addPath(squirclePath(in: bar2Rect, radius: lineH / 2))
    ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.55).cgColor)
    ctx.fillPath()

    // Short bottom bar
    let bar3Y = innerRect.minY + innerRect.height * 0.22
    let bar3Rect = CGRect(x: innerRect.minX + padX, y: bar3Y, width: (innerRect.width - padX * 2) * 0.58, height: lineH)
    ctx.addPath(squirclePath(in: bar3Rect, radius: lineH / 2))
    ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.35).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Hairline specular rim on outer squircle
    ctx.restoreGState()
    ctx.addPath(outerPath)
    ctx.setStrokeColor(NSColor(calibratedWhite: 0.0, alpha: 0.09).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.004))
    ctx.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func renderCustomIcon(sourceImage: NSImage, size: Int, raw: Bool) -> NSBitmapImageRep {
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
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }
    ctx.interpolationQuality = .high

    let targetRect: CGRect
    if raw {
        targetRect = CGRect(x: 0, y: 0, width: s, height: s)
    } else {
        let inset = s * 0.095
        targetRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
        let maskPath = squirclePath(in: targetRect, radius: targetRect.width * 0.225)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.022), blur: s * 0.05, color: NSColor(calibratedWhite: 0.0, alpha: 0.24).cgColor)
        ctx.addPath(maskPath)
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(maskPath)
        ctx.clip()
    }

    // Center-crop aspect fill
    let imgSize = sourceImage.size
    let scale = max(targetRect.width / max(1, imgSize.width), targetRect.height / max(1, imgSize.height))
    let drawW = imgSize.width * scale
    let drawH = imgSize.height * scale
    let drawRect = CGRect(
        x: targetRect.midX - drawW / 2,
        y: targetRect.midY - drawH / 2,
        width: drawW,
        height: drawH
    )
    sourceImage.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let cfg = parseArgs()

// If custom image is already an .icns and --raw is requested, copy directly
if let imgPath = cfg.imagePath, imgPath.lowercased().hasSuffix(".icns"), cfg.rawImage {
    try? FileManager.default.removeItem(atPath: cfg.outputPath)
    try FileManager.default.copyItem(atPath: imgPath, toPath: cfg.outputPath)
    exit(0)
}

var customImage: NSImage? = nil
if let imgPath = cfg.imagePath {
    guard let loaded = NSImage(contentsOfFile: imgPath) else {
        fputs("Failed to read image: \(imgPath)\n", stderr)
        exit(1)
    }
    customImage = loaded
}

let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("cue-iconset-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: tmpDir) }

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
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    let rep: NSBitmapImageRep
    if let img = customImage {
        rep = renderCustomIcon(sourceImage: img, size: px, raw: cfg.rawImage)
    } else {
        rep = renderDefaultIcon(size: px)
    }
    guard let png = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to encode PNG for \(name)\n", stderr)
        exit(1)
    }
    try png.write(to: tmpDir.appendingPathComponent(name))
}

let outURL = URL(fileURLWithPath: cfg.outputPath)
try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try? FileManager.default.removeItem(at: outURL)

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", tmpDir.path, "-o", outURL.path]
try proc.run()
proc.waitUntilExit()
if proc.terminationStatus != 0 {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(1)
}
