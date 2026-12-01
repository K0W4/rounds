import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// 1024×1024 opaque app icon: Apple system orange + white "round timer" ring open at the top.
let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let s = CGFloat(size)

// Light: orange background, white ring. Dark (argument "dark"): black background, orange ring.
let dark = CommandLine.arguments.count > 2 && CommandLine.arguments[2] == "dark"
let orange = CGColor(srgbRed: 1.0, green: 0.584, blue: 0.0, alpha: 1) // systemOrange #FF9500

// Background: subtle vertical gradient around systemOrange (#FF9500).
let gradient = CGGradient(colorsSpace: space, colors: [
    CGColor(srgbRed: 1.0, green: 0.62, blue: 0.04, alpha: 1), // top #FF9E0A
    CGColor(srgbRed: 1.0, green: 0.50, blue: 0.0, alpha: 1),  // bottom #FF8000
] as CFArray, locations: [0, 1])!
if dark {
    ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
} else {
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: s), end: CGPoint(x: 0, y: 0), options: [])
}

let white = dark ? orange : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
let center = CGPoint(x: s / 2, y: s / 2 - 20)
let radius: CGFloat = 300
let gap: CGFloat = 26 * .pi / 180 // half-gap around the top

// Ring: from just right of the top, clockwise all the way round to just left of it.
ctx.setStrokeColor(white)
ctx.setLineWidth(110)
ctx.setLineCap(.round)
ctx.addArc(center: center, radius: radius, startAngle: .pi / 2 - gap, endAngle: .pi / 2 + gap, clockwise: true)
ctx.strokePath()

// Crown dot in the gap, like a stopwatch button.
ctx.setFillColor(white)
let dot: CGFloat = 58
ctx.fillEllipse(in: CGRect(x: center.x - dot, y: center.y + radius - dot, width: dot * 2, height: dot * 2))

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
