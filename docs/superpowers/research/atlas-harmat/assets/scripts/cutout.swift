// Local subject cut-out for the Harmat figures (mezo-r36n9.433): Vision's foreground mask, free, on this Mac.
// swift cutout.swift <in.jpg> <out.png>
import Foundation
import Vision
import CoreImage
import AppKit

let args = CommandLine.arguments
guard args.count == 3, let src = CIImage(contentsOf: URL(fileURLWithPath: args[1])) else { print("usage: cutout in out"); exit(1) }
let handler = VNImageRequestHandler(ciImage: src)
let request = VNGenerateForegroundInstanceMaskRequest()
try handler.perform([request])
guard let result = request.results?.first else { print("no subject"); exit(2) }
let buffer = try result.generateMaskedImage(ofInstances: result.allInstances, from: handler, croppedToInstancesExtent: true)
let out = CIImage(cvPixelBuffer: buffer)
let ctx = CIContext()
guard let png = ctx.pngRepresentation(of: out, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!) else { exit(3) }
try png.write(to: URL(fileURLWithPath: args[2]))
print("ok \(Int(out.extent.width))x\(Int(out.extent.height))")
