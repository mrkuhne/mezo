import AppKit
// sheet out.jpg height cols file...
let a = CommandLine.arguments
let out = a[1], H = CGFloat(Double(a[2])!), cols = Int(a[3])!
let imgs = a[4...].map { p -> CGImage in NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: p)))!.cgImage! }
let gap: CGFloat = 16
var rows: [[CGImage]] = stride(from: 0, to: imgs.count, by: cols).map { Array(imgs[$0..<min($0+cols, imgs.count)]) }
func w(_ i: CGImage) -> CGFloat { H * CGFloat(i.width) / CGFloat(i.height) }
let W = rows.map { $0.reduce(gap) { $0 + w($1) + gap } }.max()!
let T = CGFloat(rows.count) * (H + gap) + gap
let c = CGContext(data: nil, width: Int(W), height: Int(T), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
c.setFillColor(CGColor(gray: 0.95, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: W, height: T)); c.interpolationQuality = .high
for (r, row) in rows.enumerated() { var x = gap; for i in row { c.draw(i, in: CGRect(x: x, y: T - CGFloat(r + 1) * (H + gap), width: w(i), height: H)); x += w(i) + gap } }
let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.86])!.write(to: URL(fileURLWithPath: out))
