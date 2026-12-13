// Prepares a generated clip for the iPhone prototypes: no sound, and the paper removed.
//   swift video-ink.swift <clip.mp4> <out-light.mp4> <out-dark.mp4>
// "light": the paper is pushed to pure white, so the app can lay the clip over any light page with a multiply blend.
// "dark":  the same frames inverted (ink light on black), for a screen blend over a dark page: chalk.
// HEVC, the source's size and frame timing, the audio track is simply not copied. No ffmpeg on this machine.

import AVFoundation
import CoreImage

let args = CommandLine.arguments
guard args.count == 4 else {
    print("usage: swift video-ink.swift <clip.mp4> <out-light.mp4> <out-dark.mp4>")
    exit(1)
}

// Levels on the encoded grey: everything at or above `white` is paper, everything at or below `black` is full ink.
let black: CGFloat = 0.07
let white: CGFloat = 0.80
let context = CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()])

func grade(_ image: CIImage, inverted: Bool) -> CIImage {
    let k = 1 / (white - black)
    let r = 0.2126 * k, g = 0.7152 * k, b = 0.0722 * k
    let sign: CGFloat = inverted ? -1 : 1
    let bias = inverted ? 1 + black * k : -black * k
    let row = CIVector(x: sign * r, y: sign * g, z: sign * b, w: 0)
    return image
        .applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": row, "inputGVector": row, "inputBVector": row,
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputBiasVector": CIVector(x: bias, y: bias, z: bias, w: 0),
        ])
        .applyingFilter("CIColorClamp", parameters: [
            "inputMinComponents": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputMaxComponents": CIVector(x: 1, y: 1, z: 1, w: 1),
        ])
}

func convert(_ input: URL, _ output: URL, inverted: Bool) throws {
    try? FileManager.default.removeItem(at: output)
    let asset = AVURLAsset(url: input)
    guard let track = asset.tracks(withMediaType: .video).first else { throw NSError(domain: "video", code: 1) }
    let size = track.naturalSize

    let reader = try AVAssetReader(asset: asset)
    let readerOutput = AVAssetReaderTrackOutput(track: track, outputSettings: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    ])
    reader.add(readerOutput)

    let writer = try AVAssetWriter(outputURL: output, fileType: .mp4)
    let writerInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.hevc,
        AVVideoWidthKey: Int(size.width),
        AVVideoHeightKey: Int(size.height),
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 1_400_000],
    ])
    writerInput.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: writerInput, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: Int(size.width),
        kCVPixelBufferHeightKey as String: Int(size.height),
    ])
    writer.add(writerInput)
    reader.startReading()
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)

    var frames = 0
    while let sample = readerOutput.copyNextSampleBuffer() {
        guard let source = CMSampleBufferGetImageBuffer(sample), let pool = adaptor.pixelBufferPool else { continue }
        var target: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target)
        guard let target else { continue }
        context.render(grade(CIImage(cvPixelBuffer: source), inverted: inverted), to: target)
        while !writerInput.isReadyForMoreMediaData { usleep(2000) }
        adaptor.append(target, withPresentationTime: CMSampleBufferGetPresentationTimeStamp(sample))
        frames += 1
    }
    writerInput.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    let bytes = (try? FileManager.default.attributesOfItem(atPath: output.path)[.size] as? Int) ?? 0
    print("\(output.lastPathComponent): \(frames) frames · \(Int(size.width))×\(Int(size.height)) · \((bytes ?? 0) / 1024) kB · \(writer.status == .completed ? "ok" : "FAILED \(String(describing: writer.error))")")
}

let input = URL(fileURLWithPath: args[1])
try convert(input, URL(fileURLWithPath: args[2]), inverted: false)
try convert(input, URL(fileURLWithPath: args[3]), inverted: true)
