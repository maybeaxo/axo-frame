import AppKit
import CoreGraphics

// Run from the repository root. Every image is drawn from geometry, type, and trigonometry.
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let samples = root.appendingPathComponent("Assets/Sample Frames")
try FileManager.default.createDirectory(at: samples, withIntermediateDirectories: true)
let gray: (CGFloat) -> NSColor = { NSColor(white: $0, alpha: 1) }

func drawPNG(width: Int, height: Int, at url: URL, draw: (CGContext) -> Void) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    draw(graphics.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: url)
}

func lettering(_ text: String, _ size: CGFloat, _ x: CGFloat, _ y: CGFloat, _ ink: NSColor, bold: Bool = false) {
    (text as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: [
        .font: NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular), .foregroundColor: ink
    ])
}

let names = ["Phase shift", "Contour field", "Fold study", "Orbit trace", "Raster bloom", "Night signal"]
for (index, name) in names.enumerated() {
    let url = samples.appendingPathComponent(name + ".png")
    try drawPNG(width: 960, height: 640, at: url) { c in
        let paper: CGFloat = index % 2 == 0 ? 0.91 : 0.085
        let ink: CGFloat = index % 2 == 0 ? 0.09 : 0.91
        c.setFillColor(gray(paper).cgColor)
        c.fill(CGRect(x: 0, y: 0, width: 960, height: 640))
        c.setStrokeColor(gray(ink).cgColor)
        c.setFillColor(gray(ink).cgColor)
        c.saveGState()
        c.clip(to: CGRect(x: 38, y: 132, width: 884, height: 442))
        switch index {
        case 0, 3:
            c.translateBy(x: 480, y: 353)
            for i in 0..<76 {
                c.saveGState()
                let t = CGFloat(i) / 75
                c.rotate(by: t * (index == 0 ? 2.45 : 3.92))
                c.setLineWidth(1.65)
                c.strokeEllipse(in: CGRect(x: -277 + t * 43, y: -70 - t * 26, width: 530, height: 143))
                c.restoreGState()
            }
        case 1, 5:
            for i in 0..<59 {
                let t = Double(i) / 58
                c.beginPath()
                for x in stride(from: 0, through: 960, by: 4) {
                    let u = Double(x) / 960
                    let hill = exp(-pow((u - 0.52) * 3.5, 2)) * cos(u * 7.6 + t * 3.4)
                    let y = 235 + t * 226 + hill * 117 + sin(u * 11 + t * 3) * Double(index + 1) * 3.6
                    let point = CGPoint(x: Double(x), y: y)
                    if x == 0 { c.move(to: point) } else { c.addLine(to: point) }
                }
                c.setLineWidth(1.2)
                c.strokePath()
            }
        case 2:
            for i in 0..<50 {
                let x = CGFloat(i) * 11
                c.beginPath()
                c.move(to: CGPoint(x: 80 + x, y: 160))
                c.addLine(to: CGPoint(x: 340 + x * 0.43, y: 550))
                c.addLine(to: CGPoint(x: 390 + x, y: 264))
                c.setLineWidth(2.1)
                c.strokePath()
            }
        default:
            for row in 0..<28 {
                for col in 0..<55 {
                    let x = CGFloat(col) * 15 + 72, y = CGFloat(row) * 15 + 147
                    let distance = hypot(x - 480, y - 355)
                    let r = 1.4 + (1 + cos(distance * 0.036)) * 2.7
                    c.fillEllipse(in: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r))
                }
            }
        }
        c.restoreGState()
        lettering("AXO   /   FORM STUDIES", 17, 40, 588, gray(ink), bold: true)
        lettering(String(format: "%02d / 06", index + 1), 17, 858, 588, gray(ink))
        c.setLineWidth(1)
        c.move(to: CGPoint(x: 40, y: 116)); c.addLine(to: CGPoint(x: 920, y: 116)); c.strokePath()
        lettering(name, 55, 37, 32, gray(ink), bold: true)
    }
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_767_268_800 - Double(index)*121)], ofItemAtPath: url.path)
}

let iconDir = root.appendingPathComponent(".build/Frame.iconset")
try FileManager.default.createDirectory(at: iconDir, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let n = base * scale
        let suffix = scale == 2 ? "@2x" : ""
        try drawPNG(width: n, height: n, at: iconDir.appendingPathComponent("icon_\(base)x\(base)\(suffix).png")) { c in
            c.scaleBy(x: CGFloat(n)/128, y: CGFloat(n)/128)
            let bounds = CGRect(x: 8, y: 8, width: 112, height: 112)
            c.addPath(CGPath(roundedRect: bounds, cornerWidth: 24, cornerHeight: 24, transform: nil))
            c.setFillColor(gray(0.10).cgColor); c.fillPath()
            c.setFillColor(gray(0.96).cgColor)
            for box in [CGRect(x: 30,y: 89,width: 48,height: 8), CGRect(x: 30,y: 52,width: 8,height: 45),
                        CGRect(x: 50,y: 31,width: 48,height: 8), CGRect(x: 90,y: 31,width: 8,height: 45)] {
                c.fill(box)
            }
        }
    }
}
