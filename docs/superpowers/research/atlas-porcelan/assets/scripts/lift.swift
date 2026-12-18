// Lifts the subject off its plain background with macOS Vision (local, free) and writes a trimmed, transparent PNG
// whose longest side is `maxSide` pixels.
//   swift lift.swift <in.png> <out.png> [maxSide] [full]   (full = keep the picture's own frame, no trimming)
import AppKit
import CoreImage
import Vision

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: lift <in> <out> [maxSide]"); exit(2) }
let maxSide = args.count > 3 ? Double(args[3]) ?? 900 : 900
let input = CIImage(contentsOf: URL(fileURLWithPath: args[1]))!

let request = VNGenerateForegroundInstanceMaskRequest()
let handler = VNImageRequestHandler(ciImage: input)
try handler.perform([request])
guard let result = request.results?.first else { print("no subject: \(args[1])"); exit(1) }
let maskBuffer = try result.generateScaledMaskForImage(forInstances: result.allInstances, from: handler)
let mask = CIImage(cvPixelBuffer: maskBuffer)

// keep the soft contact shadow out: the mask is the subject only
let cut = input.applyingFilter("CIBlendWithMask", parameters: [
    kCIInputBackgroundImageKey: CIImage.empty(), kCIInputMaskImageKey: mask])

let ctx = CIContext()
guard let cg = ctx.createCGImage(cut, from: input.extent) else { exit(1) }
// trim to the opaque bounds with a small margin
let rep = NSBitmapImageRep(cgImage: cg)
var minX = rep.pixelsWide, minY = rep.pixelsHigh, maxX = 0, maxY = 0
for y in stride(from: 0, to: rep.pixelsHigh, by: 2) {
    for x in stride(from: 0, to: rep.pixelsWide, by: 2) where (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.04 {
        minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
    }
}
let pad = 12
let full = args.count > 4 && args[4] == "full"
let crop = full ? CGRect(x: 0, y: 0, width: cg.width, height: cg.height) : CGRect(x: max(0, minX - pad), y: max(0, minY - pad),
                  width: min(rep.pixelsWide, maxX + pad) - max(0, minX - pad),
                  height: min(rep.pixelsHigh, maxY + pad) - max(0, minY - pad))
guard let trimmed = cg.cropping(to: crop) else { exit(1) }
let scale = min(1, maxSide / Double(max(trimmed.width, trimmed.height)))
let w = Int(Double(trimmed.width) * scale), h = Int(Double(trimmed.height) * scale)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let out = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
out.interpolationQuality = .high
out.draw(trimmed, in: CGRect(x: 0, y: 0, width: w, height: h))
let png = NSBitmapImageRep(cgImage: out.makeImage()!).representation(using: .png, properties: [:])!
try png.write(to: URL(fileURLWithPath: args[2]))
print("\(args[2]) \(w)x\(h) \(png.count / 1024) kB")
