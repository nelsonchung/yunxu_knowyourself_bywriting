import AppKit
import CoreGraphics
import Foundation

// Generates the YUNXU / YK app icon following ../yunxu_learning_english's layout
// with the reading-writing app's calm forest-green & sage palette.

func color(_ hex: UInt32) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return CGColor(srgbRed: r, green: g, blue: b, alpha: 1.0)
}

func renderMasterIcon(size: Int, roundedMask: Bool) -> CGImage {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = roundedMask
        ? CGImageAlphaInfo.premultipliedLast.rawValue
        : CGImageAlphaInfo.noneSkipLast.rawValue

    let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    )!

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // Note: CoreGraphics origin (0,0) is bottom-left.
    let rect = CGRect(x: 0, y: 0, width: s, height: s)
    if roundedMask {
        ctx.clear(rect)
        let cornerRadius = s * 0.22
        let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
        ctx.addPath(path)
        ctx.clip()
    }

    // Palette aligned with AppTheme (forest green + soft sage + dark ink)
    let topBandColor = color(0xB8D2C6)   // soft sage header
    let bodyColor = color(0x2E5245)      // deep forest ink body
    let monogramColor = color(0xD8E8E0)  // crisp light sage for YK
    let brandTextColor = NSColor(srgbRed: 0x1F/255.0, green: 0x2A/255.0, blue: 0x26/255.0, alpha: 1.0)

    // Bottom main body fill
    ctx.setFillColor(bodyColor)
    ctx.fill(rect)

    // Top diagonal band (matches sibling geometry: left y≈0.585*s, right y≈0.84*s from bottom)
    let bandPath = CGMutablePath()
    let leftY = s * 0.585
    let rightY = s * 0.840
    bandPath.move(to: CGPoint(x: 0, y: leftY))
    bandPath.addLine(to: CGPoint(x: s, y: rightY))
    bandPath.addLine(to: CGPoint(x: s, y: s))
    bandPath.addLine(to: CGPoint(x: 0, y: s))
    bandPath.closeSubpath()
    ctx.addPath(bandPath)
    ctx.setFillColor(topBandColor)
    ctx.fillPath()

    // Rotated "YUNXU" text along the diagonal band angle
    let angle = atan2(rightY - leftY, s)
    ctx.saveGState()
    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx

    let fontSize = s * 0.118
    let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: brandTextColor,
        .kern: s * 0.008,
    ]
    let text = NSAttributedString(string: "YUNXU", attributes: attrs)
    let textSize = text.size()

    ctx.translateBy(x: s * 0.495, y: s * 0.825)
    ctx.rotate(by: angle)
    text.draw(at: CGPoint(x: -textSize.width / 2.0, y: -textSize.height / 2.0))

    NSGraphicsContext.restoreGraphicsState()
    ctx.restoreGState()

    // Minimalist rounded open book + sleek rising fountain pen nib
    ctx.saveGState()
    ctx.setStrokeColor(monogramColor)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Warm subtle accent matching AppTheme.accent (soft amber)
    let accentColor = color(0xE09B6B)

    // 1. Open book (two curved symmetric pages)
    let spineX = s * 0.500
    let bookBottomY = s * 0.135
    let bookTopY = s * 0.340
    let pageOuterX = s * 0.195
    let pageRightX = s * 0.805
    let bookLineW = s * 0.044

    ctx.setLineWidth(bookLineW)

    // Left page
    let leftPage = CGMutablePath()
    leftPage.move(to: CGPoint(x: spineX, y: bookBottomY))
    leftPage.addQuadCurve(
        to: CGPoint(x: pageOuterX, y: bookBottomY + s * 0.036),
        control: CGPoint(x: s * 0.350, y: bookBottomY + s * 0.046)
    )
    leftPage.addLine(to: CGPoint(x: pageOuterX, y: bookTopY + s * 0.036))
    leftPage.addQuadCurve(
        to: CGPoint(x: spineX, y: bookTopY),
        control: CGPoint(x: s * 0.350, y: bookTopY + s * 0.046)
    )
    ctx.addPath(leftPage)
    ctx.strokePath()

    // Right page
    let rightPage = CGMutablePath()
    rightPage.move(to: CGPoint(x: spineX, y: bookBottomY))
    rightPage.addQuadCurve(
        to: CGPoint(x: pageRightX, y: bookBottomY + s * 0.036),
        control: CGPoint(x: s * 0.650, y: bookBottomY + s * 0.046)
    )
    rightPage.addLine(to: CGPoint(x: pageRightX, y: bookTopY + s * 0.036))
    rightPage.addQuadCurve(
        to: CGPoint(x: spineX, y: bookTopY),
        control: CGPoint(x: s * 0.650, y: bookTopY + s * 0.046)
    )
    ctx.addPath(rightPage)
    ctx.strokePath()

    // Center spine
    ctx.beginPath()
    ctx.move(to: CGPoint(x: spineX, y: bookBottomY))
    ctx.addLine(to: CGPoint(x: spineX, y: bookTopY))
    ctx.strokePath()

    // Delicate page text lines inside each page
    ctx.setLineWidth(s * 0.024)
    ctx.beginPath()
    ctx.move(to: CGPoint(x: s * 0.270, y: s * 0.295))
    ctx.addLine(to: CGPoint(x: s * 0.420, y: s * 0.285))
    ctx.move(to: CGPoint(x: s * 0.270, y: s * 0.232))
    ctx.addLine(to: CGPoint(x: s * 0.420, y: s * 0.222))
    ctx.move(to: CGPoint(x: s * 0.580, y: s * 0.285))
    ctx.addLine(to: CGPoint(x: s * 0.730, y: s * 0.295))
    ctx.move(to: CGPoint(x: s * 0.580, y: s * 0.222))
    ctx.addLine(to: CGPoint(x: s * 0.730, y: s * 0.232))
    ctx.strokePath()

    // 2. Sleek fountain pen nib rising above the open book
    let nibTipY = s * 0.610
    let nibShoulderY = s * 0.478
    let nibBaseY = s * 0.420
    let nibHalfW = s * 0.088

    let nibPath = CGMutablePath()
    nibPath.move(to: CGPoint(x: spineX, y: nibTipY))
    nibPath.addQuadCurve(
        to: CGPoint(x: spineX + nibHalfW, y: nibShoulderY),
        control: CGPoint(x: spineX + s * 0.072, y: s * 0.538)
    )
    nibPath.addLine(to: CGPoint(x: spineX + s * 0.052, y: nibBaseY))
    nibPath.addLine(to: CGPoint(x: spineX - s * 0.052, y: nibBaseY))
    nibPath.addLine(to: CGPoint(x: spineX - nibHalfW, y: nibShoulderY))
    nibPath.addQuadCurve(
        to: CGPoint(x: spineX, y: nibTipY),
        control: CGPoint(x: spineX - s * 0.072, y: s * 0.538)
    )
    nibPath.closeSubpath()

    ctx.setFillColor(accentColor)
    ctx.addPath(nibPath)
    ctx.fillPath()

    // Nib slit (stops cleanly inside the nib tip) & breather hole
    ctx.setStrokeColor(bodyColor)
    ctx.setLineWidth(s * 0.016)
    ctx.beginPath()
    ctx.move(to: CGPoint(x: spineX, y: nibTipY - s * 0.030))
    ctx.addLine(to: CGPoint(x: spineX, y: nibShoulderY + s * 0.004))
    ctx.strokePath()

    ctx.setFillColor(bodyColor)
    let holeR = s * 0.018
    ctx.fillEllipse(
        in: CGRect(x: spineX - holeR, y: nibShoulderY - holeR, width: holeR * 2, height: holeR * 2)
    )

    // Small rounded nib collar bar
    ctx.setFillColor(accentColor)
    let collarRect = CGRect(x: spineX - s * 0.062, y: s * 0.388, width: s * 0.124, height: s * 0.022)
    let collarPath = CGPath(roundedRect: collarRect, cornerWidth: s * 0.011, cornerHeight: s * 0.011, transform: nil)
    ctx.addPath(collarPath)
    ctx.fillPath()

    ctx.restoreGState()

    return ctx.makeImage()!
}

func savePNG(_ image: CGImage, to path: String, size: Int, opaque: Bool) throws {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = opaque
        ? CGImageAlphaInfo.noneSkipLast.rawValue
        : CGImageAlphaInfo.premultipliedLast.rawValue

    let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    )!
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))

    let resized = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: resized)
    let data = rep.representation(using: .png, properties: [:])!
    let url = URL(fileURLWithPath: path)
    try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )
    try data.write(to: url)
}

let cwd = FileManager.default.currentDirectoryPath
let opaqueMaster = renderMasterIcon(size: 1024, roundedMask: false)
let roundedMaster = renderMasterIcon(size: 1024, roundedMask: true)

// Source assets (matching ../yunxu_learning_english/assets/icon/)
try savePNG(roundedMaster, to: "\(cwd)/assets/icon/app_icon_yunxu_1024.png", size: 1024, opaque: false)
try savePNG(roundedMaster, to: "\(cwd)/assets/icon/app_icon_yunxu_512.png", size: 512, opaque: false)
try savePNG(opaqueMaster, to: "\(cwd)/assets/icon/app_icon_ios_1024.png", size: 1024, opaque: true)

// iOS AppIcon.appiconset (opaque RGB for App Store & Xcode compliance)
let iosDir = "\(cwd)/ios/Runner/Assets.xcassets/AppIcon.appiconset"
let iosSizes: [(String, Int)] = [
    ("Icon-App-20x20@1x.png", 20),
    ("Icon-App-20x20@2x.png", 40),
    ("Icon-App-20x20@3x.png", 60),
    ("Icon-App-29x29@1x.png", 29),
    ("Icon-App-29x29@2x.png", 58),
    ("Icon-App-29x29@3x.png", 87),
    ("Icon-App-40x40@1x.png", 40),
    ("Icon-App-40x40@2x.png", 80),
    ("Icon-App-40x40@3x.png", 120),
    ("Icon-App-60x60@2x.png", 120),
    ("Icon-App-60x60@3x.png", 180),
    ("Icon-App-76x76@1x.png", 76),
    ("Icon-App-76x76@2x.png", 152),
    ("Icon-App-83.5x83.5@2x.png", 167),
    ("Icon-App-1024x1024@1x.png", 1024),
]
for (name, px) in iosSizes {
    try savePNG(opaqueMaster, to: "\(iosDir)/\(name)", size: px, opaque: true)
}

// Android mipmap launcher icons (rounded)
let androidRes = "\(cwd)/android/app/src/main/res"
let androidSizes: [(String, Int)] = [
    ("mipmap-mdpi/ic_launcher.png", 48),
    ("mipmap-hdpi/ic_launcher.png", 72),
    ("mipmap-xhdpi/ic_launcher.png", 96),
    ("mipmap-xxhdpi/ic_launcher.png", 144),
    ("mipmap-xxxhdpi/ic_launcher.png", 192),
]
for (rel, px) in androidSizes {
    try savePNG(roundedMaster, to: "\(androidRes)/\(rel)", size: px, opaque: false)
}

// macOS AppIcon.appiconset (rounded)
let macDir = "\(cwd)/macos/Runner/Assets.xcassets/AppIcon.appiconset"
if FileManager.default.fileExists(atPath: macDir) {
    let macSizes: [(String, Int)] = [
        ("app_icon_16.png", 16),
        ("app_icon_32.png", 32),
        ("app_icon_64.png", 64),
        ("app_icon_128.png", 128),
        ("app_icon_256.png", 256),
        ("app_icon_512.png", 512),
        ("app_icon_1024.png", 1024),
    ]
    for (name, px) in macSizes {
        try savePNG(roundedMaster, to: "\(macDir)/\(name)", size: px, opaque: false)
    }
}

print("Generated YUNXU YK icons successfully for assets/, iOS, Android, and macOS.")
