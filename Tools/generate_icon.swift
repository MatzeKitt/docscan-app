#!/usr/bin/env swift
import CoreGraphics
import ImageIO
import Foundation
import UniformTypeIdentifiers

// Renders the three DocScan app-icon appearance variants (light / dark / tinted)
// as 1024×1024 PNGs into the AppIcon.appiconset next to this script's project.
//
// Design: a white document with a glowing cyan "scan beam" sweeping across it,
// on an emerald→teal gradient (light). Dark/tinted draw on a transparent
// background so the system composites its own backdrop / applies the user tint.
//
// Usage:  swift Tools/generate_icon.swift

enum Appearance { case light, dark, tinted }

let size: CGFloat = 1024

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
}

// App Store Connect rejects an upload whose light (primary) icon has an alpha
// channel at all, even a fully opaque one. So the light variant is drawn without
// one; dark and tinted keep theirs for their transparent backgrounds.
func makeContext(opaque: Bool) -> CGContext {
    CGContext(
        data: nil,
        width: Int(size),
        height: Int(size),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: (opaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue
    )!
}

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

// Rounded-rect page outline with a folded top-right corner.
func pagePath(_ rect: CGRect, fold: CGFloat, radius: CGFloat) -> CGPath {
    let p = CGMutablePath()
    let minX = rect.minX, maxX = rect.maxX, minY = rect.minY, maxY = rect.maxY
    p.move(to: CGPoint(x: minX + radius, y: minY))
    p.addLine(to: CGPoint(x: maxX - radius, y: minY))
    p.addQuadCurve(to: CGPoint(x: maxX, y: minY + radius), control: CGPoint(x: maxX, y: minY))
    p.addLine(to: CGPoint(x: maxX, y: maxY - fold))
    p.addLine(to: CGPoint(x: maxX - fold, y: maxY))
    p.addLine(to: CGPoint(x: minX + radius, y: maxY))
    p.addQuadCurve(to: CGPoint(x: minX, y: maxY - radius), control: CGPoint(x: minX, y: maxY))
    p.addLine(to: CGPoint(x: minX, y: minY + radius))
    p.addQuadCurve(to: CGPoint(x: minX + radius, y: minY), control: CGPoint(x: minX, y: minY))
    p.closeSubpath()
    return p
}

func draw(_ appearance: Appearance) -> CGImage {
    let ctx = makeContext(opaque: appearance == .light)
    let full = CGRect(x: 0, y: 0, width: size, height: size)

    // Background
    switch appearance {
    case .light:
        // Emerald → teal diagonal gradient.
        let colors = [color(0.12, 0.78, 0.60), color(0.03, 0.52, 0.55)] as CFArray
        let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                  colors: colors, locations: [0, 1])!
        ctx.drawLinearGradient(gradient,
                               start: CGPoint(x: 0, y: size),
                               end: CGPoint(x: size, y: 0),
                               options: [])
    case .dark, .tinted:
        ctx.clear(full) // transparent — system composites its own background / tint
    }

    // Palette per appearance
    let pageColor: CGColor
    let foldColor: CGColor
    let lineColor: CGColor
    let beamGlow: CGColor
    let beamCore: CGColor
    let beamBlur: CGFloat
    let shadow: CGColor?
    switch appearance {
    case .light:
        pageColor = color(1, 1, 1)
        foldColor = color(0.80, 0.90, 0.86)
        lineColor = color(0.75, 0.82, 0.80)
        beamGlow  = color(0.20, 0.95, 0.95, 0.9)
        beamCore  = color(0.72, 1.0, 0.98)
        beamBlur  = 34
        shadow    = color(0, 0.15, 0.12, 0.4)
    case .dark:
        pageColor = color(0.95, 0.96, 0.98)
        foldColor = color(0.72, 0.78, 0.86)
        lineColor = color(0.66, 0.70, 0.76)
        beamGlow  = color(0.20, 0.95, 0.95, 0.9)
        beamCore  = color(0.72, 1.0, 0.98)
        beamBlur  = 34
        shadow    = nil
    case .tinted:
        // Grayscale; the system tints by luminance. There's no color to carry the
        // beam here, so a wide glow would read as the page being sliced in two.
        // Keep the beam a crisp, barely-glowing white highlight line instead.
        pageColor = color(0.78, 0.78, 0.78)
        foldColor = color(0.60, 0.60, 0.60)
        lineColor = color(0.48, 0.48, 0.48)
        beamGlow  = color(1, 1, 1, 0.35)
        beamCore  = color(1, 1, 1)
        beamBlur  = 6
        shadow    = nil
    }

    // Document page geometry.
    let pageRect = CGRect(x: size * 0.29, y: size * 0.22, width: size * 0.42, height: size * 0.56)
    let fold: CGFloat = size * 0.11
    let radius: CGFloat = size * 0.035

    // Page fill (with drop shadow in light mode).
    ctx.saveGState()
    if let shadow { ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: shadow) }
    ctx.addPath(pagePath(pageRect, fold: fold, radius: radius))
    ctx.setFillColor(pageColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Folded corner triangle.
    let maxX = pageRect.maxX, maxY = pageRect.maxY
    let foldPath = CGMutablePath()
    foldPath.move(to: CGPoint(x: maxX - fold, y: maxY))
    foldPath.addLine(to: CGPoint(x: maxX, y: maxY - fold))
    foldPath.addLine(to: CGPoint(x: maxX - fold, y: maxY - fold))
    foldPath.closeSubpath()
    ctx.addPath(foldPath)
    ctx.setFillColor(foldColor)
    ctx.fillPath()

    // A few bold text lines, clipped to the page.
    ctx.saveGState()
    ctx.addPath(pagePath(pageRect, fold: fold, radius: radius))
    ctx.clip()
    ctx.setFillColor(lineColor)
    let lineX = pageRect.minX + size * 0.055
    let lineW = pageRect.width - size * 0.11
    let lineH: CGFloat = size * 0.026
    for (i, factor) in [0.65, 1.0, 0.9].enumerated() {
        let r = CGRect(x: lineX,
                       y: pageRect.maxY - fold - size * 0.07 - CGFloat(i) * size * 0.075,
                       width: lineW * CGFloat(factor), height: lineH)
        ctx.addPath(roundedRectPath(r, radius: lineH / 2))
        ctx.fillPath()
    }
    ctx.restoreGState()

    // Glowing scan beam sweeping across the page and a little beyond.
    let beamY = pageRect.minY + pageRect.height * 0.34
    let beamRect = CGRect(x: pageRect.minX - size * 0.06, y: beamY - size * 0.011,
                          width: pageRect.width + size * 0.12, height: size * 0.022)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: beamBlur, color: beamGlow)
    ctx.addPath(roundedRectPath(beamRect, radius: beamRect.height / 2))
    ctx.setFillColor(beamGlow)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(roundedRectPath(beamRect, radius: beamRect.height / 2))
    ctx.setFillColor(beamCore)
    ctx.fillPath()

    // Caret markers at each beam end.
    ctx.setStrokeColor(beamCore)
    ctx.setLineWidth(size * 0.02)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    let cs = size * 0.035
    func caret(_ x: CGFloat, _ dir: CGFloat) {
        ctx.move(to: CGPoint(x: x, y: beamY + cs))
        ctx.addLine(to: CGPoint(x: x + dir * cs, y: beamY))
        ctx.addLine(to: CGPoint(x: x, y: beamY - cs))
        ctx.strokePath()
    }
    caret(pageRect.minX - size * 0.075, 1)
    caret(pageRect.maxX + size * 0.075, -1)

    return ctx.makeImage()!
}

func write(_ image: CGImage, to url: URL) {
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
    print("Wrote \(url.lastPathComponent)")
}

let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
let iconSet = scriptURL
    .deletingLastPathComponent()
    .appendingPathComponent("Resources/Assets.xcassets/AppIcon.appiconset")
try? FileManager.default.createDirectory(at: iconSet, withIntermediateDirectories: true)

write(draw(.light), to: iconSet.appendingPathComponent("icon-light.png"))
write(draw(.dark), to: iconSet.appendingPathComponent("icon-dark.png"))
write(draw(.tinted), to: iconSet.appendingPathComponent("icon-tinted.png"))
