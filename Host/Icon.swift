import AppKit

// Original app icon drawn from basic paths. No system glyphs are exported.
let output = URL(filePath: ".build/Display.iconset", directoryHint: .isDirectory)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for size in [16,32,128,256,512] {
    for scale in 1...2 {
        let n = size*scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let transform = NSAffineTransform()
        transform.scale(by: CGFloat(n)/1024)
        transform.concat()
        let base = NSBezierPath(roundedRect: NSRect(x: 92,y: 92,width: 840,height: 840), xRadius: 194,yRadius: 194)
        let blue = NSColor(srgbRed: 0,green: 136/255,blue: 1,alpha: 1)
        let indigo = NSColor(srgbRed: 86/255,green: 74/255,blue: 222/255,alpha: 1)
        NSGradient(starting: indigo, ending: blue)!.draw(in: base,angle: 75)
        func display(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ foreground: Bool) {
            let panel = NSBezierPath(roundedRect: NSRect(x:x,y:y,width:w,height:h),xRadius: 44,yRadius: 44)
            NSColor.white.withAlphaComponent(foreground ? 1 : 0.74).setFill()
            NSBezierPath(roundedRect: NSRect(x:x+w*0.46,y:y-60,width:w*0.08,height:62),xRadius:10,yRadius:10).fill()
            NSBezierPath(roundedRect: NSRect(x:x+w*0.29,y:y-75,width:w*0.42,height:36),xRadius:18,yRadius:18).fill()
            if foreground { NSGradient(starting: indigo, ending: blue)!.draw(in: panel, angle: 50) }
            NSColor.white.withAlphaComponent(foreground ? 1 : 0.74).setStroke()
            panel.lineWidth = 38
            panel.stroke()
        }
        display(211,474,418,282,false)
        display(442,334,370,248,true)
        NSGraphicsContext.current = nil
        let file = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: output.appending(path: file))
    }
}
