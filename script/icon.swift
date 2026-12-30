import AppKit

let folder = URL(fileURLWithPath: "build/Posture.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for pointSize in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = pointSize * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(pixels)/100, y: CGFloat(pixels)/100)
        let tile = NSBezierPath(roundedRect: NSRect(x: 9, y: 9, width: 82, height: 82), xRadius: 19, yRadius: 19)
        NSGradient(starting: NSColor(srgbRed: 0.06, green: 0.73, blue: 0.65, alpha: 1),
                   ending: NSColor(srgbRed: 0, green: 0.32, blue: 0.44, alpha: 1))!.draw(in: tile, angle: -75)
        NSColor.white.set()
        NSBezierPath(ovalIn: NSRect(x: 39, y: 61, width: 14, height: 14)).fill()
        let body = NSBezierPath()
        body.lineCapStyle = .round
        body.lineJoinStyle = .round
        body.lineWidth = 7
        body.move(to: NSPoint(x: 45, y: 53))
        body.line(to: NSPoint(x: 45, y: 39))
        body.line(to: NSPoint(x: 62, y: 39))
        body.line(to: NSPoint(x: 68, y: 26))
        body.move(to: NSPoint(x: 46, y: 54))
        body.line(to: NSPoint(x: 57, y: 50))
        body.line(to: NSPoint(x: 69, y: 50))
        body.stroke()
        let chair = NSBezierPath()
        chair.lineWidth = 5
        chair.lineCapStyle = .round
        chair.move(to: NSPoint(x: 30, y: 53))
        chair.line(to: NSPoint(x: 30, y: 37))
        chair.curve(to: NSPoint(x: 40, y: 27), controlPoint1: NSPoint(x: 30, y: 30), controlPoint2: NSPoint(x: 33, y: 27))
        chair.line(to: NSPoint(x: 51, y: 27))
        NSColor(white: 1, alpha: 0.68).set()
        chair.stroke()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("icon_\(pointSize)x\(pointSize)\(suffix).png"))
    }
}
