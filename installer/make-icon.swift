// Draws the app icon (a castle tower on a blue tile) and writes installer/AppIcon.icns.
// Usage: swift installer/make-icon.swift <output.icns>
import AppKit

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let t = NSAffineTransform(); t.scale(by: CGFloat(px) / 1024); t.concat()

    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: NSColor(srgbRed: 0.16, green: 0.36, blue: 0.62, alpha: 1),
               ending: NSColor(srgbRed: 0.05, green: 0.12, blue: 0.27, alpha: 1))!.draw(in: tile, angle: -90)

    let tower = NSBezierPath()
    tower.appendRect(NSRect(x: 352, y: 250, width: 320, height: 330))
    tower.appendRect(NSRect(x: 302, y: 570, width: 420, height: 100))
    for x in [302, 462, 622] { tower.appendRect(NSRect(x: x, y: 660, width: 100, height: 90)) }
    tower.appendRect(NSRect(x: 262, y: 230, width: 500, height: 60))
    NSColor(srgbRed: 0.95, green: 0.78, blue: 0.40, alpha: 1).setFill(); tower.fill()

    let door = NSBezierPath()
    door.move(to: NSPoint(x: 442, y: 290)); door.line(to: NSPoint(x: 442, y: 400))
    door.appendArc(withCenter: NSPoint(x: 512, y: 400), radius: 70, startAngle: 180, endAngle: 0, clockwise: true)
    door.line(to: NSPoint(x: 582, y: 290)); door.close()
    NSColor(srgbRed: 0.06, green: 0.15, blue: 0.32, alpha: 1).setFill(); door.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let set = FileManager.default.temporaryDirectory.appendingPathComponent("aoe4-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] {
    try draw(s).write(to: set.appendingPathComponent("icon_\(s)x\(s).png"))
    try draw(s * 2).write(to: set.appendingPathComponent("icon_\(s)x\(s)@2x.png"))
}
let p = try Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", "-o", out.path, set.path])
p.waitUntilExit()
try FileManager.default.removeItem(at: set)
exit(p.terminationStatus)
