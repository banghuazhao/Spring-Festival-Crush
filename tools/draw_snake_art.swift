#!/usr/bin/env swift
// Draws the Jade Grotto art: the Snake tile and its board background.
//
//   swift tools/draw_snake_art.swift
import AppKit
import CoreImage

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("SpringFestivalCrush/Assets.xcassets")

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func canvas(_ width: Int, _ height: Int) -> CGContext {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: 1, y: -1)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.interpolationQuality = .high
    return context
}

func gradient(_ stops: [(UInt32, CGFloat)]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
               colors: stops.map { color($0.0) } as CFArray, locations: stops.map(\.1))!
}

func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil)
}

func resampled(_ image: CGImage, width: Int, height: Int) -> CGImage {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
}

func writeJPEG(_ image: CGImage, to url: URL, quality: CGFloat) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    try rep.representation(using: .jpeg, properties: [.compressionFactor: quality])!.write(to: url)
}

func drawSnakeTile() -> CGImage {
    let c = canvas(1024, 1024)
    c.scaleBy(x: 4, y: 4)
    // Coils, drawn back to front so the head sits on top.
    let coils: [(CGFloat, CGFloat, CGFloat, CGFloat, UInt32)] = [
        (128, 168, 78, 46, 0x1E6B52),
        (128, 118, 58, 34, 0x248F68),
        (128, 78, 36, 24, 0x2FA978)
    ]
    for (x, y, rx, ry, hex) in coils {
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: 4), blur: 6, color: color(0x0E3A2C, 0.35))
        c.addPath(ellipse(x, y, rx, ry))
        c.setFillColor(color(hex))
        c.fillPath()
        c.restoreGState()
        c.addPath(ellipse(x, y - ry * 0.15, rx * 0.72, ry * 0.38))
        c.setFillColor(color(0xE7F6C9, 0.85))
        c.fillPath()
    }
    // Head.
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: 3), blur: 5, color: color(0x0E3A2C, 0.4))
    c.addPath(ellipse(128, 46, 34, 26))
    c.setFillColor(color(0x3CB87A))
    c.fillPath()
    c.restoreGState()
    c.addPath(ellipse(128, 50, 18, 10))
    c.setFillColor(color(0xF4F8D8))
    c.fillPath()
    for side in [-1.0, 1.0] {
        let eye = CGPoint(x: 128 + CGFloat(side) * 12, y: 40)
        c.addPath(ellipse(eye.x, eye.y, 5.5, 5.5))
        c.setFillColor(color(0x16382C))
        c.fillPath()
        c.addPath(ellipse(eye.x - 1.2, eye.y - 1.2, 1.6, 1.6))
        c.setFillColor(color(0xFFF6C8))
        c.fillPath()
    }
    c.setStrokeColor(color(0xC4483A))
    c.setLineWidth(2.2)
    c.move(to: CGPoint(x: 128, y: 58))
    c.addLine(to: CGPoint(x: 122, y: 68))
    c.move(to: CGPoint(x: 128, y: 58))
    c.addLine(to: CGPoint(x: 134, y: 68))
    c.strokePath()
    return resampled(c.makeImage()!, width: 256, height: 256)
}

func drawBackground() -> CGImage {
    let width = 887, height = 1774
    let w = CGFloat(width), h = CGFloat(height)
    let c = canvas(width, height)
    c.drawLinearGradient(gradient([(0x143E36, 0), (0x1E6A56, 0.22), (0x7FCB9A, 0.48), (0xD7F0D4, 0.72), (0x8FB89A, 1)]),
                         start: .zero, end: CGPoint(x: 0, y: h), options: [])
    let shaft = CGPoint(x: w * 0.5, y: h * 0.08)
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [color(0xFFF8D2, 0.9), color(0xE7F6C8, 0.28), color(0xFFFFFF, 0)] as CFArray,
                          locations: [0, 0.35, 1])!
    c.drawRadialGradient(glow, startCenter: shaft, startRadius: 0, endCenter: shaft, endRadius: w * 0.55, options: [])
    // Cave walls.
    c.setFillColor(color(0x1A4A3C, 0.55))
    c.addPath(ellipse(0, h * 0.45, 180, h * 0.42)); c.fillPath()
    c.addPath(ellipse(w, h * 0.5, 200, h * 0.4)); c.fillPath()
    // Hanging vines.
    c.setStrokeColor(color(0x2E8F62, 0.8))
    c.setLineWidth(10)
    for x in stride(from: 70.0, through: w - 70, by: 90) {
        c.move(to: CGPoint(x: x, y: 40))
        c.addCurve(to: CGPoint(x: x + 18, y: 280), control1: CGPoint(x: x - 20, y: 120), control2: CGPoint(x: x + 30, y: 200))
        c.strokePath()
        c.addPath(ellipse(x + 18, 290, 16, 8))
        c.setFillColor(color(0x3CB87A))
        c.fillPath()
        c.setStrokeColor(color(0x2E8F62, 0.8))
    }
    // Pool.
    c.setFillColor(color(0x1E6B62, 0.45))
    c.fill(CGRect(x: 0, y: h * 0.78, width: w, height: h * 0.22))
    c.addPath(ellipse(w * 0.5, h * 0.8, w * 0.42, 36))
    c.setFillColor(color(0xD8FFF0, 0.35))
    c.fillPath()
    return c.makeImage()!
}

func contents(_ filename: String, scaled: Bool) -> String {
    scaled
        ? "{\n  \"images\": [\n    {\"filename\": \"\(filename)\", \"idiom\": \"universal\", \"scale\": \"1x\"},\n    {\"idiom\": \"universal\", \"scale\": \"2x\"},\n    {\"idiom\": \"universal\", \"scale\": \"3x\"}\n  ],\n  \"info\": {\"author\": \"xcode\", \"version\": 1}\n}\n"
        : "{\n  \"images\": [{\"filename\": \"\(filename)\", \"idiom\": \"universal\"}],\n  \"info\": {\"author\": \"xcode\", \"version\": 1}\n}\n"
}

let tileSet = assets.appendingPathComponent("Sprites/SnakeTile.imageset")
let backgroundSet = assets.appendingPathComponent("Background/SnakeBoardBackground.imageset")
try FileManager.default.createDirectory(at: tileSet, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: backgroundSet, withIntermediateDirectories: true)
try writePNG(drawSnakeTile(), to: tileSet.appendingPathComponent("SnakeTile.png"))
try writeJPEG(drawBackground(), to: backgroundSet.appendingPathComponent("SnakeBoardBackground.jpg"), quality: 0.82)
try contents("SnakeTile.png", scaled: false).write(to: tileSet.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
try contents("SnakeBoardBackground.jpg", scaled: true).write(to: backgroundSet.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("Snake art written")
