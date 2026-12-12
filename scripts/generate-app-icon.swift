// Regenerate the macOS icon set with swift scripts/generate-app-icon.swift.
import AppKit

private func ink(_ rgb: Int, _ opacity: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((rgb >> 16) & 255) / 255,
        green: CGFloat((rgb >> 8) & 255) / 255,
        blue: CGFloat(rgb & 255) / 255, alpha: opacity)
}

private let space = CGColorSpace(name: CGColorSpace.sRGB)!
private let white = ink(0xffffff)

func render(_ size: Int, at destination: URL) throws {
    let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(size) / 1024
    ctx.translateBy(x: 0, y: CGFloat(size))
    ctx.scaleBy(x: scale, y: -scale)
    let mini = size <= 32

    func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ r: CGFloat) -> CGPath {
        CGPath(
            roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerWidth: r, cornerHeight: r,
            transform: nil)
    }
    func fill(_ path: CGPath, _ color: CGColor) {
        ctx.addPath(path)
        ctx.setFillColor(color)
        ctx.fillPath()
    }
    func shade(_ path: CGPath, _ colors: [CGColor], _ start: CGPoint, _ end: CGPoint) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
        ctx.drawLinearGradient(
            gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }
    func shadow(_ path: CGPath, _ y: CGFloat, _ blur: CGFloat, _ color: CGColor) {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -y * scale), blur: blur * scale, color: color)
        fill(path, ink(0x163da5))
        ctx.restoreGState()
    }

    // A continuous-corner tile, with the same optical margin at each scale.
    let tile = CGMutablePath()
    tile.move(to: CGPoint(x: 512, y: 100))
    for index in 0..<4 {
        let t = CGAffineTransform(translationX: 512, y: 512).rotated(by: CGFloat(index) * .pi / 2)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y).applying(t) }
        tile.addLine(to: p(104, -412))
        tile.addCurve(to: p(353, -353), control1: p(249, -412), control2: p(302, -404))
        tile.addCurve(to: p(412, -104), control1: p(404, -302), control2: p(412, -249))
        tile.addLine(to: p(412, 0))
    }
    tile.closeSubpath()
    if size >= 32 { shadow(tile, 14, 25, ink(0x061435, 0.32)) }
    shade(tile, [ink(0x48c7fe), ink(0x1977f6), ink(0x153bc1)], CGPoint(x: 412, y: 100), CGPoint(x: 601, y: 935))
    ctx.saveGState()
    ctx.addPath(tile)
    ctx.clip()
    ctx.addPath(tile)
    ctx.setLineWidth(9)
    ctx.setStrokeColor(ink(0xffffff, 0.25))
    ctx.strokePath()
    ctx.restoreGState()

    // The keyboard is also the body of the lock.
    let hoop = CGMutablePath()
    hoop.move(to: CGPoint(x: 369, y: 490))
    hoop.addLine(to: CGPoint(x: 369, y: 385))
    hoop.addCurve(
        to: CGPoint(x: 655, y: 385), control1: CGPoint(x: 369, y: 191), control2: CGPoint(x: 655, y: 191))
    hoop.addLine(to: CGPoint(x: 655, y: 490))
    let shackle = hoop.copy(strokingWithWidth: mini ? 96 : 80, lineCap: .butt, lineJoin: .round, miterLimit: 1)
    shadow(shackle, 8, 16, ink(0x07145a, 0.28))
    shade(shackle, [white, ink(0xddecff), ink(0xa6c5f7)], CGPoint(x: 512, y: 240), CGPoint(x: 512, y: 438))
    let base = rect(226, 424, 572, 352, 80)
    shadow(base, 20, 36, ink(0x050637, 0.36))
    shade(base, [ink(0xb7d2ff), ink(0x94b9f7)], CGPoint(x: 226, y: 424), CGPoint(x: 798, y: 760))
    let deck = rect(226, 420, 572, 335, 80)
    shade(deck, [white, ink(0xe2eeff)], CGPoint(x: 512, y: 424), CGPoint(x: 512, y: 755))
    func key(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        let surface = rect(x, y, w, h, min(h / 2, 15))
        shade(surface, [ink(0x164cc4), ink(0x267ef3)], CGPoint(x: 512, y: y), CGPoint(x: 512, y: y + h))
    }
    if mini {
        for i in 0..<3 { key(292 + CGFloat(i) * 169, 491, 102, 87) }
        key(336, 626, 352, 66)
    } else {
        for row in 0..<2 {
            for column in 0..<5 { key(288 + CGFloat(column) * 94, 481 + CGFloat(row) * 82, 72, 61) }
        }
        key(348, 651, 328, 45)
    }
    let bitmap = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try bitmap.representation(using: .png, properties: [:])!.write(to: destination)
}

let directory = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appendingPathComponent("lockinput/Assets.xcassets/AppIcon.appiconset")
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)" + (scale == 2 ? "@2x" : "") + ".png"
        try render(points * scale, at: directory.appendingPathComponent(name))
    }
}
