#!/usr/bin/env swift
//
// Renders the Flash Chars app icon: a flash card bearing 部 (bù, "radical" as
// in 部首), with its 阝 radical picked out in the accent colour.
//
// Usage: swift scripts/make_icon.swift [output-dir]
//        (defaults to FlashChars/Assets.xcassets/AppIcon.appiconset)

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let S: CGFloat = 1024
let out = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "FlashChars/Assets.xcassets/AppIcon.appiconset"

func rgb(_ r: Int, _ g: Int, _ b: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: a)
}

func glyphPath(_ text: String, font: String, size: CGFloat) -> (CGPath, CGRect) {
    let f = CTFontCreateWithName(font as CFString, size, nil)
    var chars = Array(text.utf16)
    var glyphs = [CGGlyph](repeating: 0, count: chars.count)
    CTFontGetGlyphsForCharacters(f, &chars, &glyphs, chars.count)
    let path = CTFontCreatePathForGlyph(f, glyphs[0], nil)!
    return (path, path.boundingBoxOfPath)
}

enum Variant { case light, dark, tinted }

func render(_ v: Variant) -> CGImage {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8,
                        bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let red = rgb(199, 41, 41), deep = rgb(120, 18, 24)

    // Background
    switch v {
    case .light:
        let g = CGGradient(colorsSpace: cs, colors: [rgb(214, 58, 52), deep] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: S), end: CGPoint(x: S, y: 0), options: [])
    case .dark, .tinted:
        break   // transparent: the system supplies the backdrop
    }

    // Card, tilted slightly
    ctx.saveGState()
    ctx.translateBy(x: S / 2, y: S / 2)
    ctx.rotate(by: -0.07)
    let card = CGRect(x: -330, y: -380, width: 660, height: 760)
    let cardPath = CGPath(roundedRect: card, cornerWidth: 70, cornerHeight: 70, transform: nil)
    if v == .light {
        ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 50, color: rgb(40, 0, 0, 0.45))
    }
    ctx.addPath(cardPath)
    switch v {
    case .light: ctx.setFillColor(rgb(252, 246, 234))
    case .dark: ctx.setFillColor(rgb(44, 40, 38))
    case .tinted: ctx.setFillColor(rgb(255, 255, 255, 0.18))
    }
    ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)

    // 部: draw the whole glyph in ink, then clip to the right third and redraw
    // in the accent so 阝 stands out.
    let (path, box) = glyphPath("部", font: "PingFangTC-Semibold", size: 560)
    var t = CGAffineTransform(translationX: -box.midX, y: -box.midY)
    let placed = path.copy(using: &t)!
    let ink: CGColor, accent: CGColor
    switch v {
    case .light: ink = rgb(38, 30, 28); accent = red
    case .dark: ink = rgb(245, 238, 226); accent = rgb(255, 96, 84)
    case .tinted: ink = rgb(255, 255, 255, 0.95); accent = rgb(255, 255, 255, 0.55)
    }
    ctx.addPath(placed); ctx.setFillColor(ink); ctx.fillPath()
    ctx.saveGState()
    ctx.clip(to: CGRect(x: box.width * 0.085, y: -S, width: S, height: 2 * S))
    ctx.addPath(placed); ctx.setFillColor(accent); ctx.fillPath()
    ctx.restoreGState()
    ctx.restoreGState()
    return ctx.makeImage()!
}

func write(_ img: CGImage, _ name: String) {
    let url = URL(fileURLWithPath: out).appendingPathComponent(name)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}

try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
write(render(.light), "icon-light.png")
write(render(.dark), "icon-dark.png")
write(render(.tinted), "icon-tinted.png")
let contents = """
{
  "images" : [
    { "filename" : "icon-light.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
    { "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ],
      "filename" : "icon-dark.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
    { "appearances" : [ { "appearance" : "luminosity", "value" : "tinted" } ],
      "filename" : "icon-tinted.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
"""
try! contents.write(toFile: out + "/Contents.json", atomically: true, encoding: .utf8)
print("wrote icons to \(out)")
