// Cuts the subject out of a studio shot on a plain backdrop, locally and for free (Vision's subject lifting),
// crops to the subject, scales the long side down to <maxSide> and writes a PNG with alpha.
//
//   swift lift.swift <maxSide> <outDir> <in.jpg> [<in.jpg> …]
//
// Atlas — Menta design experiment (mezo-r36n9.437). No network, no paid call.

import Foundation
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins

let args = CommandLine.arguments
guard args.count >= 4, let side = Double(args[1]) else {
    print("usage: swift lift.swift <maxSide> <outDir> <in.jpg> …"); exit(2)
}
let maxSide = CGFloat(side)
let outDir = URL(fileURLWithPath: args[2], isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
let ctx = CIContext(options: [.useSoftwareRenderer: false])
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

for path in args.dropFirst(3) {
    let url = URL(fileURLWithPath: path)
    guard let ci = CIImage(contentsOf: url) else { print("SKIP \(url.lastPathComponent): unreadable"); continue }
    let handler = VNImageRequestHandler(ciImage: ci)
    let request = VNGenerateForegroundInstanceMaskRequest()
    do {
        try handler.perform([request])
        guard let found = request.results?.first, !found.allInstances.isEmpty else {
            print("SKIP \(url.lastPathComponent): no subject"); continue
        }
        let buffer = try found.generateMaskedImage(ofInstances: found.allInstances, from: handler,
                                                   croppedToInstancesExtent: true)
        var cut = CIImage(cvPixelBuffer: buffer)
        let scale = min(1, maxSide / max(cut.extent.width, cut.extent.height))
        if scale < 1 {
            let f = CIFilter.lanczosScaleTransform()
            f.inputImage = cut; f.scale = Float(scale); f.aspectRatio = 1
            cut = f.outputImage ?? cut
        }
        cut = cut.transformed(by: .init(translationX: -cut.extent.minX, y: -cut.extent.minY))
        let out = outDir.appendingPathComponent(url.deletingPathExtension().lastPathComponent + ".png")
        try ctx.writePNGRepresentation(of: cut, to: out, format: .RGBA8, colorSpace: srgb)
        let kb = ((try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? 0) / 1024
        print("OK \(out.lastPathComponent)  \(Int(cut.extent.width))×\(Int(cut.extent.height))  \(kb) kB")
    } catch {
        print("FAIL \(url.lastPathComponent): \(error.localizedDescription)")
    }
}
