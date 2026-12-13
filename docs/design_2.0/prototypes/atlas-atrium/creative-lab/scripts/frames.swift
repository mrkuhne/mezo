// Extracts evenly spaced frames from a clip (first and last included) and prints its basic facts.
//   swift frames.swift <clip.mp4> <out-dir> <count>
// No ffmpeg on this machine; AVFoundation is enough for a motion review.

import AVFoundation
import AppKit

let args = CommandLine.arguments
guard args.count == 4, let count = Int(args[3]), count >= 2 else {
    print("usage: swift frames.swift <clip.mp4> <out-dir> <count>")
    exit(1)
}
let url = URL(fileURLWithPath: args[1])
let outDir = URL(fileURLWithPath: args[2])
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let asset = AVURLAsset(url: url)
let duration = CMTimeGetSeconds(asset.duration)
let video = asset.tracks(withMediaType: .video).first
let audio = asset.tracks(withMediaType: .audio)
let size = video?.naturalSize ?? .zero
print(String(format: "duration %.2f s · %d×%d · %.1f fps · audio tracks %d",
             duration, Int(size.width), Int(size.height), video?.nominalFrameRate ?? 0, audio.count))

let generator = AVAssetImageGenerator(asset: asset)
generator.appliesPreferredTrackTransform = true
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = .zero

let stem = url.deletingPathExtension().lastPathComponent
let last = max(duration - 0.05, 0)
for i in 0..<count {
    let t = last * Double(i) / Double(count - 1)
    let time = CMTime(seconds: t, preferredTimescale: 600)
    guard let cg = try? generator.copyCGImage(at: time, actualTime: nil) else {
        print("frame \(i) failed at \(t)")
        continue
    }
    let rep = NSBitmapImageRep(cgImage: cg)
    guard let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.9]) else { continue }
    let name = String(format: "%@-f%02d.jpg", stem, i)
    try data.write(to: outDir.appendingPathComponent(name))
}
print("wrote \(count) frames to \(outDir.path)")
