// Design review only. Run from the repository root. No app, discovery, or capture.
// swift Design/RenderPreviews.swift
// swift Design/RenderPreviews.swift --dark
// swift Design/RenderPreviews.swift --pairs
// Output stays under .build, separate from the reviewed designs.
import Accelerate
import AppKit

let output = URL(fileURLWithPath: ".build/DesignReview", isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
if CommandLine.arguments.contains("--pairs") {
  let dir = output
  for name in [
    "Receiver-C", "Receiver-D", "Receiver-E", "Host-C", "Host-D", "Host-D-Waiting",
    "Host-D-Connected", "Receiver-Passcode", "Host-D-Waiting-Red", "Host-D-Connected-Red",
    "Host-D-Confirm-Waiting", "Host-D-Confirm-Connected",
  ] {
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: 1312, pixelsHigh: 628, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current!.imageInterpolation = .high
    for i in 0..<2 {
      let file = name + (i == 0 ? "" : "-Dark") + ".png"
      let preview = NSImage(contentsOf: dir.appendingPathComponent(file))!
      preview.draw(in: NSRect(x: i * 656, y: 0, width: 656, height: 628))
    }
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(
      to: dir.appendingPathComponent(name + "-Pair.png"))
  }

  exit(0)
}
let night = CommandLine.arguments.contains("--dark")
_ = NSApplication.shared
let appearance = NSAppearance(named: night ? .darkAqua : .aqua)!
if night { NSApp.appearance = appearance }
func resolved(_ color: NSColor) -> NSColor {
  var result: NSColor!
  appearance.performAsCurrentDrawingAppearance { result = color.usingColorSpace(.sRGB) }
  return result
}

typealias C = NSColor
typealias Rect = NSRect
let windowWidth: CGFloat = 520
let windowHeight: CGFloat = 524
let left: CGFloat = 36
let inner = windowWidth - 2 * left
let black = night ? resolved(.labelColor).withAlphaComponent(0.94) : C.labelColor
let ink = black.withAlphaComponent(night ? 0.73 : 0.66)
let blue = night ? resolved(.systemBlue).blended(withFraction: 0.16, of: .white)! : C.systemBlue
let white =
  night
  ? resolved(.underPageBackgroundColor).blended(withFraction: 0.025, of: .white)!
  : C.controlBackgroundColor
let hair = night ? C.white.withAlphaComponent(0.14) : C.black.withAlphaComponent(0.105)
let window =
  night ? resolved(.windowBackgroundColor) : C.white.blended(withFraction: 0.043, of: .black)!
func shadow(_ y: CGFloat, _ r: CGFloat, _ alpha: CGFloat, _ body: () -> Void) {
  NSGraphicsContext.saveGraphicsState()
  let s = NSShadow()
  s.shadowOffset = NSSize(width: 0, height: -y)
  s.shadowBlurRadius = r
  s.shadowColor = C.black.withAlphaComponent(alpha)
  s.set()
  body()
  NSGraphicsContext.restoreGraphicsState()
}
func rounded(
  _ r: Rect, _ radius: CGFloat, _ fill: C, _ border: C? = nil, _ thickness: CGFloat = 0.5
) {
  let path = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
  fill.setFill()
  path.fill()
  if let edge = border {
    let p = NSBezierPath(
      roundedRect: r.insetBy(dx: thickness / 2, dy: thickness / 2), xRadius: radius - thickness / 2,
      yRadius: radius - thickness / 2)
    edge.setStroke()
    p.lineWidth = thickness
    p.stroke()
  }
}
func label(
  _ text: String, _ x: CGFloat, _ cy: CGFloat, _ fontSize: CGFloat = 13,
  _ weight: NSFont.Weight = .regular, _ color: C = black, _ align: NSTextAlignment = .left,
  digits: Bool = false
) {
  let font =
    digits
    ? NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: weight)
    : NSFont.systemFont(ofSize: fontSize, weight: weight)
  let attr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
  let size = (text as NSString).size(withAttributes: attr)
  let posX = x - (align == .center ? size.width / 2 : (align == .right ? size.width : 0))
  let y = cy - size.height / 2
  (text as NSString).draw(
    at: NSPoint(x: (posX * 2).rounded() / 2, y: (y * 2).rounded() / 2), withAttributes: attr)
}
func sf(
  _ name: String, _ cx: CGFloat, _ cy: CGFloat, _ width: CGFloat, _ height: CGFloat,
  _ color: C = blue, _ weight: NSFont.Weight = .regular
) {
  let config = NSImage.SymbolConfiguration(pointSize: height, weight: weight).applying(
    NSImage.SymbolConfiguration(paletteColors: [
      color, color.withAlphaComponent(name == "lock.display" ? 0.78 : 0.15),
      color.withAlphaComponent(0.08),
    ]))
  guard
    let icon = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
      .withSymbolConfiguration(config)
  else { fatalError(name) }
  let ratio = min(width / icon.size.width, height / icon.size.height)
  let w = (icon.size.width * ratio * 2).rounded() / 2
  let h = (icon.size.height * ratio * 2).rounded() / 2
  icon.draw(
    in: Rect(
      x: ((cx - w / 2) * 2).rounded() / 2, y: ((cy - h / 2) * 2).rounded() / 2, width: w, height: h),
    from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true,
    hints: [.interpolation: NSImageInterpolation.high])
}
let scene = Rect(x: -68, y: -52, width: 656, height: 628)
func paint(_ hex: Int) -> C {
  C(
    srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
    blue: CGFloat(hex & 255) / 255, alpha: 1)
}
func drawArt() {
  // Original curved fields for this static mock desktop.
  func fill(_ p: NSBezierPath, _ a: [Int], _ b: [Int], _ angle: CGFloat) {
    NSGradient(colors: (night ? b : a).map(paint))!.draw(in: p, angle: angle)
  }
  func layer(
    _ start: CGFloat, _ c1: NSPoint, _ c2: NSPoint, _ end: CGFloat, _ a: [Int], _ b: [Int],
    _ angle: CGFloat
  ) {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: scene.minX, y: start))
    p.curve(to: NSPoint(x: scene.maxX, y: end), controlPoint1: c1, controlPoint2: c2)
    p.line(to: NSPoint(x: scene.maxX, y: scene.maxY))
    p.line(to: NSPoint(x: scene.minX, y: scene.maxY))
    p.close()
    fill(p, a, b, angle)
  }
  fill(
    NSBezierPath(rect: scene), [0x77a6ff, 0xb7cdff, 0xfdcfcd, 0xffb987],
    [0x131646, 0x38369e, 0x933e97, 0xf47d75], 16)
  layer(
    87, .init(x: 190, y: 326), .init(x: 378, y: -156), -121,
    [0xa7e7ff, 0x8bb5ff, 0xc3a8ff, 0xffcad1], [0x219bef, 0x3055ca, 0x7060dc, 0xe69aed], -34)
  layer(
    248, .init(x: 155, y: 9), .init(x: 421, y: 218), -64, [0x4e8af8, 0x6263df, 0xad94ed, 0xffcadf],
    [0x102c8b, 0x362797, 0x6651bf, 0xe986da], -31)
  layer(
    282, .init(x: 94, y: 40), .init(x: 404, y: 254), -14, [0x213aa3, 0x5855e5, 0x7179ff, 0xff9dae],
    [0x0c1543, 0x221477, 0x5a39bd, 0xf48497], -23)
  layer(
    378, .init(x: 60, y: 130), .init(x: 272, y: 375), 112,
    [0x43befc, 0x87e9ff, 0x7abaff, 0x367eea, 0x2836a1],
    [0x021854, 0x2b73f0, 0x3063df, 0x2026a0, 0x100843], 26)
  layer(
    415, .init(x: 172, y: 558), .init(x: 320, y: 16), 175,
    [0x1544ac, 0x326afa, 0x288bf3, 0xa5f3ff], [0x121555, 0x3e35db, 0x0068e7, 0x39d4ff], -38)
  layer(
    435, .init(x: 173, y: 573), .init(x: 331, y: 54), 194,
    [0x221b81, 0x2359d5, 0x509fff, 0x6ccff4], [0x080726, 0x081368, 0x1247ad, 0x2e88ec], -55)
  layer(
    581, .init(x: 197, y: 512), .init(x: 256, y: 214), 350,
    [0x8273ff, 0x7996ff, 0x66c3ff, 0xc0f9ff], [0x231759, 0x212bb1, 0x1082d2, 0x45edec], -32)
  layer(
    633, .init(x: 95, y: 479), .init(x: 327, y: 355), 405,
    [0x3c45d8, 0x436ce3, 0x20b5fb, 0x6cf0e0], [0x100e52, 0x19207e, 0x134acd, 0x0ca4b3], -14)
}
func backdrop() -> NSImage {
  let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(scene.width * 2), pixelsHigh: Int(scene.height * 2),
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  bitmap.size = scene.size
  let ctx = NSGraphicsContext(bitmapImageRep: bitmap)!.cgContext
  ctx.translateBy(x: 0, y: scene.height)
  ctx.scaleBy(x: 1, y: -1)
  ctx.translateBy(x: -scene.minX, y: -scene.minY)
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
  drawArt()
  NSGraphicsContext.restoreGraphicsState()
  let temp = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: bitmap.pixelsWide, pixelsHigh: bitmap.pixelsHigh,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: bitmap.bytesPerRow, bitsPerPixel: 0)!
  func buf(_ b: NSBitmapImageRep) -> vImage_Buffer {
    vImage_Buffer(
      data: b.bitmapData!, height: vImagePixelCount(b.pixelsHigh),
      width: vImagePixelCount(b.pixelsWide), rowBytes: b.bytesPerRow)
  }
  var a = buf(bitmap)
  var b = buf(temp)
  for _ in 0..<3 {
    let e = vImageBoxConvolve_ARGB8888(
      &a, &b, nil, 0, 0, 99, 99, nil, vImage_Flags(kvImageEdgeExtend))
    precondition(e == kvImageNoError)
    swap(&a, &b)
  }
  return NSImage(cgImage: temp.cgImage!, size: scene.size)
}
let frosted = backdrop()
func chrome() {
  drawArt()
  let r = Rect(x: 0, y: 0, width: windowWidth, height: windowHeight)
  let curve = NSBezierPath(roundedRect: r, xRadius: 25, yRadius: 25)
  shadow(9, 23, night ? 0.55 : 0.35) { rounded(r, 25, window) }
  shadow(2, 7, night ? 0.40 : 0.15) { rounded(r, 25, window) }
  NSGraphicsContext.saveGraphicsState()
  curve.addClip()
  frosted.draw(
    in: scene, from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
  let haze = night ? C.black.blended(withFraction: 0.10, of: .white)! : C.white
  let op: [CGFloat] = night ? [0.62, 0.76, 0.65] : [0.62, 0.79, 0.68]
  NSGradient(colors: op.map { haze.withAlphaComponent($0) })!.draw(in: r, angle: 81)
  NSGraphicsContext.restoreGraphicsState()
  rounded(r.insetBy(dx: -0.5, dy: -0.5), 25.5, .clear, .black.withAlphaComponent(0.25))
  rounded(r, 25, .clear, .white.withAlphaComponent(night ? 0.22 : 0.72), 1)
  for (i, c) in [C.systemRed, C.systemYellow, C.systemGreen].enumerated() {
    rounded(Rect(x: 18 + CGFloat(i * 20), y: 18, width: 13, height: 13), 6.5, c, hair)
  }
  label("Open Air Display", windowWidth / 2, 24, 13, .semibold, black, .center)
}
func glass(_ r: Rect, accent: Bool = false, corner: CGFloat? = nil) {
  let radius = corner ?? r.height / 2
  if night {
    let base: C =
      accent
      ? resolved(.selectedContentBackgroundColor).blended(
        withFraction: 0.21, of: resolved(.systemBlue))!
      : window.blended(withFraction: r.height == 42 ? 0.20 : 0.13, of: .white)!
    shadow(2, 5, 0.35) {
      rounded(
        r, radius, accent ? base : base.withAlphaComponent(night ? 0.59 : 0.66),
        .black.withAlphaComponent(0.5))
    }
    let shine = NSBezierPath(
      roundedRect: r.insetBy(dx: 0.5, dy: 0.5), xRadius: radius - 0.5, yRadius: radius - 0.5)
    let high = C.white.withAlphaComponent(accent ? 0.11 : 0.094)
    let low = C.black.withAlphaComponent(0.03)
    NSGradient(colors: [high, low, high.withAlphaComponent(0.02)])!.draw(in: shine, angle: 90)
    rounded(r.insetBy(dx: 0.5, dy: 0.5), radius - 0.5, .clear, .white.withAlphaComponent(0.14), 0.7)
    let inner = NSBezierPath(
      roundedRect: r.insetBy(dx: 1, dy: 1), xRadius: radius - 1, yRadius: radius - 1)
    NSGraphicsContext.saveGraphicsState()
    inner.lineWidth = 1
    C.white.withAlphaComponent(0.22).setStroke()
    NSBezierPath(rect: Rect(x: r.minX, y: r.minY, width: r.width, height: 2)).addClip()
    inner.stroke()
    NSGraphicsContext.restoreGraphicsState()
  } else {
    let base: C =
      accent ? blue.blended(withFraction: 0.19, of: .black)! : C.white.withAlphaComponent(0.65)
    shadow(2, 5, accent ? 0.14 : 0.12) {
      rounded(
        r, radius, accent ? base : base.withAlphaComponent(night ? 0.59 : 0.66),
        .black.withAlphaComponent(0.13))
    }
    let shine = NSBezierPath(
      roundedRect: r.insetBy(dx: 0.5, dy: 0.5), xRadius: radius - 0.5, yRadius: radius - 0.5)
    let high: C = accent ? C.white.withAlphaComponent(0.09) : .white
    let low: C = accent ? C.black.withAlphaComponent(0.03) : C.black.withAlphaComponent(0.031)
    NSGradient(colors: [high, low, high.withAlphaComponent(0.04)])!.draw(in: shine, angle: 90)
    let inner = NSBezierPath(
      roundedRect: r.insetBy(dx: 1, dy: 1), xRadius: radius - 1, yRadius: radius - 1)
    NSGraphicsContext.saveGraphicsState()
    inner.lineWidth = 1.25
    (accent ? C.white.withAlphaComponent(0.28) : .white).setStroke()
    NSBezierPath(rect: Rect(x: r.minX, y: r.minY, width: r.width, height: 3)).addClip()
    inner.stroke()
    NSGraphicsContext.restoreGraphicsState()
    if !accent { rounded(r.insetBy(dx: 1, dy: 1), radius - 1, .clear, .white, 1) }
  }
}
func action(_ text: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat) {
  let r = Rect(x: x, y: y, width: w, height: 36)
  glass(r, accent: true)
  label(text, r.midX, r.midY, 14, .semibold, .white, .center)
}
func field(_ r: Rect, focused: Bool) {
  if focused { rounded(r.insetBy(dx: -2.5, dy: -2.5), 12.5, blue.withAlphaComponent(0.36)) }
  rounded(
    r, 10, white.withAlphaComponent(night ? 0.61 : 0.75),
    focused
      ? blue.withAlphaComponent(0.8)
      : (night ? C.white.withAlphaComponent(0.34) : C.black.withAlphaComponent(0.21)),
    focused ? 1 : 0.75)
}
func row(_ y: CGFloat, _ symbol: String, _ name: String, _ address: String, _ isWifi: Bool) {
  sf(symbol, left + 32, y, 34, 30, blue, .regular)
  label(name, left + 60, y - 9, 14, .medium)
  label(address, left + 60, y + 10, 12, .regular, ink, .left, digits: true)
  let edge = windowWidth - left - 40
  sf(isWifi ? "wifi" : "bolt.fill", edge - (isWifi ? 41 : 79), y, 16, 16, ink, .medium)
  label(isWifi ? "Wi-Fi" : "Thunderbolt", edge, y, 12, .regular, ink, .right)
  sf(
    "chevron.right", windowWidth - left - 20, y, 10, 13,
    black.withAlphaComponent(night ? 0.60 : 0.50),
    .semibold)
}
func passcode() {
  chrome()
  let back = Rect(x: left, y: 62, width: 76, height: 32)
  glass(back)
  sf("chevron.left", left + 18, 78, 10, 14, black, .semibold)
  label("Back", left + 31, 78, 13, .medium)
  sf("lock.display", windowWidth / 2, 157, 70, 60, blue, .regular)
  label("Enter Passcode", windowWidth / 2, 217, 26, .bold, black, .center)
  label(
    "Use the 8-digit code shown on Maya’s MacBook Air.", windowWidth / 2, 247, 14, .regular, ink,
    .center)
  let width: CGFloat = 40
  let space: CGFloat = 8
  let middle: CGFloat = 16
  let origin = (windowWidth - (8 * width + 7 * space + middle)) / 2
  for i in 0..<8 {
    let r = Rect(
      x: origin + CGFloat(i) * (width + space) + (i > 3 ? middle : 0), y: 285, width: width,
      height: 49)
    field(r, focused: i == 0)
    if i == 0 { rounded(Rect(x: r.midX - 1, y: r.midY - 11, width: 2, height: 22), 1, blue) }
  }
  action("Connect", windowWidth / 2 - 64, 374, 128)
}
func render(_ filename: String, body: () -> Void) throws {
  let scale: CGFloat = 2
  let width = Int(scene.width * scale)
  let height = Int(scene.height * scale)
  let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
    bitsPerPixel: 0)!
  bitmap.size = NSSize(width: CGFloat(width) / scale, height: CGFloat(height) / scale)
  let ctx = NSGraphicsContext(bitmapImageRep: bitmap)!.cgContext
  ctx.translateBy(x: 0, y: scene.height)
  ctx.scaleBy(x: 1, y: -1)
  ctx.translateBy(x: -scene.minX, y: -scene.minY)
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
  appearance.performAsCurrentDrawingAppearance { body() }
  NSGraphicsContext.restoreGraphicsState()
  let data = bitmap.representation(using: .png, properties: [:])!
  try data.write(to: output.appendingPathComponent(filename + (night ? "-Dark.png" : ".png")))
}
let linkBlue =
  night
  ? blue.blended(withFraction: 0.39, of: .white)! : blue.blended(withFraction: 0.24, of: .black)!
func heading(_ y: CGFloat) {
  label("How will you use this Mac?", windowWidth / 2, y, 26, .bold, black, .center)
}
func receiverForm() {
  label("Host IP Address", left, 254, 13, .semibold)
  let input = Rect(x: left, y: 272, width: inner - 120, height: 36)
  field(input, focused: true)
  label(
    "192.168.1.10", left + 14, input.midY, 14, .regular,
    black.withAlphaComponent(night ? 0.62 : 0.58), .left, digits: true)
  action("Continue", windowWidth - left - 104, 272, 104)
  label("Nearby Hosts", left, 347, 13, .semibold)
  let list = Rect(x: left, y: 364, width: inner, height: 120)
  rounded(list, 16, white.withAlphaComponent(night ? 0.65 : 0.72), hair)
  row(394, "laptopcomputer", "Maya’s MacBook Air", "192.168.1.24", true)
  rounded(Rect(x: left + 60, y: 423.5, width: inner - 60, height: 0.5), 0, C.separatorColor)
  row(454, "macstudio", "Theo’s Mac Studio", "169.254.38.12", false)
}
func hostForm() {
  label("Connection", left, 254, 13, .semibold)
  rounded(
    Rect(x: left, y: 272, width: inner, height: 108), 16,
    white.withAlphaComponent(night ? 0.65 : 0.72), hair)
  sf("wifi", left + 30, 299, 25, 24, blue, .medium)
  label("Wi-Fi", left + 54, 299, 14, .medium)
  sf("checkmark", windowWidth - left - 24, 299, 20, 18, blue, .bold)
  rounded(Rect(x: left + 54, y: 325.5, width: inner - 54, height: 0.5), 0, C.separatorColor)
  sf("bolt.fill", left + 30, 353, 21, 22, ink, .medium)
  label("Thunderbolt", left + 54, 353, 14, .medium)
  label("Cable disconnected", windowWidth - left - 18, 353, 13, .regular, ink, .right)
  label(
    "Pair up to two displays, each with its own code.", windowWidth / 2, 413, 14, .regular, ink,
    .center)
  action("Start Hosting", windowWidth / 2 - 78, 446, 156)
}
func roles(_ host: Bool) {
  chrome()
  sf("display.2", windowWidth / 2, 81, 60, 47, blue)
  heading(128)
  let track = Rect(x: left, y: 162, width: inner, height: 50)
  rounded(
    track, 25, night ? C.white.withAlphaComponent(0.073) : C.black.withAlphaComponent(0.074),
    night ? C.white.withAlphaComponent(0.10) : C.black.withAlphaComponent(0.09))
  let sel = Rect(x: host ? windowWidth / 2 : left + 4, y: 166, width: inner / 2 - 4, height: 42)
  glass(sel)
  let receiverX = left + inner / 4 + 2
  let hostX = windowWidth - left - inner / 4 - 2
  sf("display", receiverX - 60, 187, 24, 21, host ? black : linkBlue, .medium)
  label(
    "Use as Display", receiverX + 15, 187, 14, host ? .medium : .semibold, host ? black : linkBlue,
    .center)
  sf("laptopcomputer", hostX - 71, 187, 26, 22, host ? linkBlue : black, .medium)
  label(
    "Host on This Mac", hostX + 17, 187, 14, host ? .semibold : .medium, host ? linkBlue : black,
    .center)
  if host { hostForm() } else { receiverForm() }
}
func arrowMac(_ x: CGFloat, _ y: CGFloat, _ color: C) {
  sf("laptopcomputer", x, y, 54, 44, color, .regular)
  sf("arrow.up.right", x, y - 1, 15, 15, color, .bold)
}
func tiles(host: Bool = false) {
  chrome()
  heading(76)
  for index in 0...1 {
    let receiver = index == 0
    let selected = receiver != host
    let box = Rect(x: left + 232 * CGFloat(index), y: 112, width: 216, height: 110)
    let x = box.midX
    if selected {
      rounded(box, 18, white.withAlphaComponent(0.62))
      rounded(box, 18, blue.withAlphaComponent(night ? 0.16 : 0.075), blue, 1.75)
      let check = Rect(x: box.maxX - 30, y: box.minY + 12, width: 18, height: 18)
      rounded(check, 9, night ? resolved(.selectedContentBackgroundColor) : linkBlue)
      sf("checkmark", check.midX, check.midY, 12, 12, .white, .bold)
    } else {
      glass(box, corner: 18)
    }
    if receiver {
      sf("display", x, 143, 44, 38, selected ? linkBlue : black)
    } else {
      arrowMac(x, 143, selected ? linkBlue : black)
    }
    label(
      receiver ? "Use as Display" : "Host on This Mac", x, 180, 15, .semibold,
      selected ? linkBlue : black, .center)
    label(
      receiver ? "Extend another Mac’s desktop" : "Extend this Mac’s desktop", x, 201, 12, .regular,
      ink, .center)
  }
  if host { hostForm() } else { receiverForm() }
}

// Fictional example. Hosting controls are drawn only and never call into the app.
let stopLabel = resolved(.systemRed).blended(
  withFraction: night ? 0.46 : 0.40, of: night ? .white : .black)!
func destructiveGlass(_ box: Rect) {
  glass(box)
  if night {
    rounded(box.insetBy(dx: 1, dy: 1), box.height / 2 - 1, .black.withAlphaComponent(0.20))
  }
}
func hostSession(connected: Bool, redStop: Bool = false) {
  chrome()
  func secondary(
    _ text: String, _ cy: CGFloat, _ width: CGFloat, inset: CGFloat = 16, icon: String? = nil,
    destructive: Bool = false
  ) {
    let box = Rect(x: windowWidth - left - inset - width, y: cy - 15, width: width, height: 30)
    if destructive { destructiveGlass(box) } else { glass(box) }
    if let icon {
      sf(icon, box.minX + 18, cy, 15, 16, black, .medium)
    }
    label(
      text, box.midX + (icon == nil ? 0 : 10), cy, 13, destructive ? .semibold : .medium,
      destructive ? stopLabel : black, .center)
  }
  func group(_ y: CGFloat, _ height: CGFloat) {
    rounded(
      Rect(x: left, y: y, width: inner, height: height), 16,
      white.withAlphaComponent(night ? 0.65 : 0.72), hair)
  }
  sf("wifi", left + 15, 81, 31, 28, linkBlue, .semibold)
  label("Hosting on Wi-Fi", left + 42, 81, 22, .bold)
  secondary("Stop Hosting", 81, 118, inset: 0, destructive: redStop)
  if connected {
    sf("bolt.fill", left + 9, 126, 16, 19, linkBlue, .medium)
    label("Thunderbolt is available.", left + 26, 126, 14, .medium, ink)
    secondary("Use Thunderbolt…", 126, 148, inset: 0)
  } else {
    label(
      "Enter the host IP in the app or open the address in a browser.", left, 126, 14, .regular, ink
    )
  }
  group(161, 140)
  label("Host address", left + 20, 184, 13, .regular, ink)
  label("http://192.168.1.10:8787", left + 20, 207, 18, .semibold, black, .left, digits: true)
  secondary("Copy", 196, 84, icon: "doc.on.doc")
  rounded(Rect(x: left + 20, y: 230.5, width: inner - 40, height: 0.5), 0, C.separatorColor)
  label(
    connected ? "Passcode for the next display" : "One-time passcode", left + 20, 252, 13, .regular,
    ink)
  label("••••  ••••", left + 20, 277, 26, .semibold)
  secondary("New Code", 266, 106)
  label("Displays", left, 337, 14, .semibold)
  label("Arrange Displays…", windowWidth - left, 337, 13, .medium, linkBlue, .right)
  group(356, 128)
  for index in 0...1 {
    let y = CGFloat(388 + index * 64)
    let active = connected && index == 0
    sf("display", left + 32, y, 32, 28, active ? linkBlue : ink)
    label("Open Air " + String(index + 1), left + 60, active ? y - 10 : y, 14, .medium)
    if active {
      label("Streaming · 2560 × 1600 HiDPI", left + 60, y + 10, 12, .regular, ink)
      secondary("Disconnect", y, 106)
    } else {
      label("Available", windowWidth - left - 20, y, 13, .regular, ink, .right)
    }
  }
  rounded(Rect(x: left + 60, y: 419.5, width: inner - 60, height: 0.5), 0, C.separatorColor)
}
// Static alert artwork. Cancel represents both the default and escape actions.
// The only destructive choice is the explicit Stop Hosting confirmation.
func stopSheet(connected: Bool) {
  hostSession(connected: connected, redStop: true)
  rounded(
    Rect(x: 0, y: 0, width: windowWidth, height: windowHeight), 25,
    .black.withAlphaComponent(night ? 0.45 : 0.255))
  let sheet = Rect(x: 96, y: 150, width: 328, height: 212)
  let middle = sheet.midX
  shadow(12, 27, night ? 0.56 : 0.30) { rounded(sheet, 24, window) }
  shadow(2, 6, 0.16) { rounded(sheet, 24, white) }
  let shape = NSBezierPath(roundedRect: sheet, xRadius: 24, yRadius: 24)
  NSGradient(
    colors: night ? [paint(0x40424E), paint(0x30333E)] : [paint(0xFCFCFF), paint(0xF0F3FA)])!.draw(
      in: shape, angle: 78)
  rounded(sheet, 24, .clear, .white.withAlphaComponent(night ? 0.23 : 0.86), 1)
  let icon = Rect(x: middle - 24, y: 170, width: 48, height: 48)
  shadow(1, 3, 0.17) { rounded(icon, 12, blue) }
  NSGradient(colors: [resolved(.systemIndigo), resolved(.systemBlue)])!.draw(
    in: NSBezierPath(roundedRect: icon, xRadius: 12, yRadius: 12), angle: 55)
  rounded(icon, 12, .clear, .white.withAlphaComponent(0.32), 0.75)
  sf("display.2", middle, 194, 37, 34, .white, .medium)
  label("Stop Hosting?", middle, 242, 17, .bold, black, .center)
  let lines =
    connected
    ? ["Open Air 1 will disconnect. Its windows", "may move back to this Mac."]
    : ["The current pairing code will expire.", "You can start hosting again at any time."]
  for (idx, line) in lines.enumerated() {
    label(line, middle, 267 + CGFloat(idx) * 17, 13, .regular, black, .center)
  }
  let stop = Rect(x: sheet.minX + 20, y: 308, width: 138, height: 34)
  destructiveGlass(stop)
  label("Stop Hosting", stop.midX, stop.midY, 13, .semibold, stopLabel, .center)
  let cancel = Rect(x: sheet.maxX - 158, y: 308, width: 138, height: 34)
  glass(cancel, accent: true)
  label("Cancel", cancel.midX - 7, cancel.midY, 13, .semibold, .white, .center)
  sf("return", cancel.midX + 27, cancel.midY, 14, 13, .white, .medium)
}
func hostFirst() {
  chrome()
  heading(76)
  let box = Rect(x: left, y: 111, width: inner, height: 78)
  glass(box, corner: 19)
  arrowMac(left + 43, box.midY, linkBlue)
  label("Host on This Mac", left + 82, box.midY - 10, 16, .semibold)
  label("Extend this desktop to other computers.", left + 82, box.midY + 12, 13, .regular, ink)
  sf("chevron.right", box.maxX - 25, box.midY, 12, 17, ink, .semibold)
  for x in [left, windowWidth - left - 113] {
    rounded(Rect(x: x, y: 221.5, width: 113, height: 0.5), 0, C.separatorColor)
  }
  label("Or use this Mac as a display", windowWidth / 2, 222, 14, .medium, ink, .center)
  receiverForm()
}
try render("Receiver-C") { roles(false) }
try render("Receiver-D") { tiles() }
try render("Receiver-E") { hostFirst() }
try render("Host-C") { roles(true) }
try render("Host-D") { tiles(host: true) }
try render("Host-D-Waiting") { hostSession(connected: false) }
try render("Host-D-Connected") { hostSession(connected: true) }

try render("Receiver-Passcode") { passcode() }

// Preserve the original D review images and render the revised treatment separately.
try render("Host-D-Waiting-Red") { hostSession(connected: false, redStop: true) }
try render("Host-D-Connected-Red") { hostSession(connected: true, redStop: true) }
try render("Host-D-Confirm-Waiting") { stopSheet(connected: false) }
try render("Host-D-Confirm-Connected") { stopSheet(connected: true) }
