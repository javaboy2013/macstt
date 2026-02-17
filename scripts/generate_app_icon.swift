import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: swift scripts/generate_app_icon.swift <output_png_path>\n", stderr)
    exit(1)
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let canvasSize: CGFloat = 1024
let canvasRect = CGRect(x: 0, y: 0, width: canvasSize, height: canvasSize)
let safeRect = canvasRect.insetBy(dx: 42, dy: 42)

let image = NSImage(size: NSSize(width: canvasSize, height: canvasSize))
image.lockFocus()

guard let context = NSGraphicsContext.current?.cgContext else {
    fputs("Failed to obtain graphics context.\n", stderr)
    exit(1)
}

let roundedPath = CGPath(
    roundedRect: safeRect,
    cornerWidth: 220,
    cornerHeight: 220,
    transform: nil
)
context.saveGState()
context.addPath(roundedPath)
context.clip()

let bgColors = [
    NSColor(calibratedRed: 0.06, green: 0.17, blue: 0.47, alpha: 1.0).cgColor,
    NSColor(calibratedRed: 0.06, green: 0.64, blue: 0.67, alpha: 1.0).cgColor
] as CFArray

if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bgColors, locations: [0.0, 1.0]) {
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: safeRect.minX, y: safeRect.maxY),
        end: CGPoint(x: safeRect.maxX, y: safeRect.minY),
        options: []
    )
}

let glowColors = [
    NSColor(calibratedRed: 1.0, green: 0.69, blue: 0.28, alpha: 0.36).cgColor,
    NSColor(calibratedRed: 1.0, green: 0.69, blue: 0.28, alpha: 0.0).cgColor
] as CFArray

if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 1.0]) {
    let center = CGPoint(x: safeRect.midX, y: safeRect.midY + 40)
    context.drawRadialGradient(
        glow,
        startCenter: center,
        startRadius: 20,
        endCenter: center,
        endRadius: 380,
        options: [.drawsAfterEndLocation]
    )
}

context.restoreGState()

let waveColor = NSColor(calibratedRed: 1.0, green: 0.72, blue: 0.32, alpha: 0.94).cgColor
context.setFillColor(waveColor)
let barWidth: CGFloat = 34
let gap: CGFloat = 22
let barHeights: [CGFloat] = [120, 200, 270, 200, 120]
let totalWidth = CGFloat(barHeights.count) * barWidth + CGFloat(barHeights.count - 1) * gap
var originX = canvasRect.midX - totalWidth / 2

for barHeight in barHeights {
    let rect = CGRect(x: originX, y: 220, width: barWidth, height: barHeight)
    let path = CGPath(roundedRect: rect, cornerWidth: barWidth / 2, cornerHeight: barWidth / 2, transform: nil)
    context.addPath(path)
    context.fillPath()
    originX += barWidth + gap
}

context.setFillColor(NSColor.white.cgColor)

let micBody = CGRect(x: 398, y: 420, width: 228, height: 294)
let micBodyPath = CGPath(roundedRect: micBody, cornerWidth: 114, cornerHeight: 114, transform: nil)
context.addPath(micBodyPath)
context.fillPath()

let stem = CGRect(x: 494, y: 330, width: 36, height: 94)
let stemPath = CGPath(roundedRect: stem, cornerWidth: 18, cornerHeight: 18, transform: nil)
context.addPath(stemPath)
context.fillPath()

let base = CGRect(x: 430, y: 280, width: 164, height: 34)
let basePath = CGPath(roundedRect: base, cornerWidth: 17, cornerHeight: 17, transform: nil)
context.addPath(basePath)
context.fillPath()

context.setStrokeColor(NSColor.white.cgColor)
context.setLineWidth(26)
context.setLineCap(.round)
context.addArc(center: CGPoint(x: 512, y: 462), radius: 176, startAngle: .pi, endAngle: 0, clockwise: false)
context.strokePath()

let borderPath = CGPath(
    roundedRect: safeRect,
    cornerWidth: 220,
    cornerHeight: 220,
    transform: nil
)
context.addPath(borderPath)
context.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.2).cgColor)
context.setLineWidth(6)
context.strokePath()

image.unlockFocus()

guard let tiffData = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiffData),
      let pngData = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG icon.\n", stderr)
    exit(1)
}

do {
    try FileManager.default.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true,
        attributes: nil
    )
    try pngData.write(to: outputURL)
} catch {
    fputs("Failed to write icon: \(error)\n", stderr)
    exit(1)
}
