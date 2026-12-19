#!/usr/bin/env swift

import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count == 3 else {
    fputs("Usage: make-icns.swift <input.png> <output.iconset>\n", stderr)
    exit(1)
}

let inputPath = CommandLine.arguments[1]
let iconsetPath = CommandLine.arguments[2]

let inputURL = URL(fileURLWithPath: inputPath)
guard let sourceImage = NSImage(contentsOf: inputURL),
      let sourceCGImage = sourceImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Error: Could not load PNG image at \(inputPath)\n", stderr)
    exit(1)
}

// Render 1024x1024 master canvas with macOS HIG squircle-style rounded square (832x832 centered)
let masterSize = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let masterCtx = CGContext(
    data: nil,
    width: masterSize,
    height: masterSize,
    bitsPerComponent: 8,
    bytesPerRow: masterSize * 4,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("Error: Could not create master CGContext\n", stderr)
    exit(1)
}

masterCtx.clear(CGRect(x: 0, y: 0, width: masterSize, height: masterSize))
masterCtx.interpolationQuality = .high

let insetRect = CGRect(x: 96, y: 96, width: 832, height: 832)
let clipPath = CGPath(
    roundedRect: insetRect,
    cornerWidth: 185,
    cornerHeight: 185,
    transform: nil
)

// Subtle ambient drop shadow under the icon tile
masterCtx.saveGState()
masterCtx.setShadow(
    offset: CGSize(width: 0, height: -14),
    blur: 28,
    color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.42)
)
masterCtx.setFillColor(CGColor(red: 0.10, green: 0.10, blue: 0.11, alpha: 1.0))
masterCtx.addPath(clipPath)
masterCtx.fillPath()
masterCtx.restoreGState()

// Clip and draw artwork full-bleed inside the 832x832 rounded tile
masterCtx.saveGState()
masterCtx.addPath(clipPath)
masterCtx.clip()
masterCtx.draw(sourceCGImage, in: insetRect)

// Subtle 1px top highlight rim for native macOS polish
masterCtx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.12))
masterCtx.setLineWidth(2.0)
masterCtx.addPath(clipPath)
masterCtx.strokePath()
masterCtx.restoreGState()

guard let masterCGImage = masterCtx.makeImage() else {
    fputs("Error: Failed to create master CGImage\n", stderr)
    exit(1)
}

let iconsetURL = URL(fileURLWithPath: iconsetPath, isDirectory: true)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

let specs: [(filename: String, pixels: Int)] = [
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

for spec in specs {
    let px = spec.pixels
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: px * 4,
        bitsPerPixel: 32
    ) else {
        fputs("Error: Could not allocate NSBitmapImageRep for \(spec.filename)\n", stderr)
        exit(1)
    }

    guard let ctx = NSGraphicsContext(bitmapImageRep: rep)?.cgContext else {
        fputs("Error: Could not get CGContext for \(spec.filename)\n", stderr)
        exit(1)
    }

    ctx.interpolationQuality = .high
    ctx.clear(CGRect(x: 0, y: 0, width: px, height: px))
    ctx.draw(masterCGImage, in: CGRect(x: 0, y: 0, width: px, height: px))

    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        fputs("Error: Could not encode PNG for \(spec.filename)\n", stderr)
        exit(1)
    }

    let outURL = iconsetURL.appendingPathComponent(spec.filename)
    try pngData.write(to: outURL)
}

print("Generated \(specs.count) iconset PNGs in \(iconsetPath)")
