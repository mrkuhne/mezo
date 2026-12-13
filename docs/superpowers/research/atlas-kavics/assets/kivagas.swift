// Usage: swift kivagas.swift <in.jpg|png> <out.png> [longSidePx=720] [dropInstances=1,2]
// Vision foreground-instance mask -> transparent PNG, cropped to the object with ~6 % padding.
import Foundation
import Vision
import CoreImage
import AppKit
let a = CommandLine.arguments
let inURL = URL(fileURLWithPath: a[1]), outURL = URL(fileURLWithPath: a[2])
let longSide = a.count > 3 ? CGFloat(Double(a[3])!) : 720
let drop = Set((a.count > 4 ? a[4] : "").split(separator: ",").compactMap { Int($0) })
let src = CIImage(contentsOf: inURL)!
let handler = VNImageRequestHandler(url: inURL)
let req = VNGenerateForegroundInstanceMaskRequest()
try handler.perform([req])
guard let obs = req.results?.first else { print("no mask"); exit(1) }
var keep = obs.allInstances
for d in drop { keep.remove(d) }
print("instances:", obs.allInstances.sorted(), "kept:", keep.sorted())
let buf = try obs.generateMaskedImage(ofInstances: keep, from: handler, croppedToInstancesExtent: false)
let ctx = CIContext()
var img = CIImage(cvPixelBuffer: buf)
let full = ctx.createCGImage(img, from: img.extent)!
// alpha bounding box
let w = full.width, h = full.height
var px = [UInt8](repeating: 0, count: w*h*4)
let cs = CGColorSpaceCreateDeviceRGB()
let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
c.draw(full, in: CGRect(x: 0, y: 0, width: w, height: h))
var x0 = w, x1 = 0, y0 = h, y1 = 0
for y in 0..<h { for x in 0..<w where px[(y*w+x)*4+3] > 8 { x0 = min(x0,x); x1 = max(x1,x); y0 = min(y0,y); y1 = max(y1,y) } }
let bw = x1-x0+1, bh = y1-y0+1
let pad = Int(Double(max(bw,bh)) * 0.06)
let cw = bw + 2*pad, ch = bh + 2*pad
let scale = longSide / CGFloat(max(cw,ch))
let ow = Int((CGFloat(cw)*scale).rounded()), oh = Int((CGFloat(ch)*scale).rounded())
let o = CGContext(data: nil, width: ow, height: oh, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
o.interpolationQuality = CGInterpolationQuality.high
// CGContext origin is bottom-left; px scan above is top-left, so convert y
let by0 = h - 1 - y1
o.draw(full, in: CGRect(x: CGFloat(-(x0-pad))*scale, y: CGFloat(-(by0-pad))*scale, width: CGFloat(w)*scale, height: CGFloat(h)*scale))
let rep = NSBitmapImageRep(cgImage: o.makeImage()!)
try rep.representation(using: .png, properties: [:])!.write(to: outURL)
print("wrote", outURL.lastPathComponent, ow, "x", oh)
