// Reads the film from stdin (per frame: zoom as f32, then the world and the titles as 1920x1080
// BGRA), moves the camera, lays the titles over it, and writes H.264 + AAC with the given WAV.
// usage: encode SOUND.wav OUT.mp4 [STILL_DIR SECOND...]   (stills: saves those frames as PNG too)
import AVFoundation
import CoreImage

let (w, h, fps) = (1920, 1080, Int32(60))
let args = CommandLine.arguments
let out = URL(fileURLWithPath: args[2])
try? FileManager.default.removeItem(at: out)

let writer = try AVAssetWriter(outputURL: out, fileType: .mp4)
let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
    AVVideoColorPropertiesKey: [
        AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
    ],
    AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: 14_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
        AVVideoMaxKeyFrameIntervalKey: 120,
    ],
])
let pixels = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h,
])
let sounds = AVURLAsset(url: URL(fileURLWithPath: args[1]))
let track = try await sounds.loadTracks(withMediaType: .audio)[0]
let reader = try AVAssetReader(asset: sounds)
let pcm = AVAssetReaderTrackOutput(track: track, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false])
reader.add(pcm)
let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000])
video.expectsMediaDataInRealTime = false
writer.add(video)
writer.add(audio)
writer.shouldOptimizeForNetworkUse = true
guard writer.startWriting(), reader.startReading() else { fatalError("\(String(describing: writer.error)) \(String(describing: reader.error))") }
writer.startSession(atSourceTime: .zero)

let sound = DispatchGroup()
sound.enter()
audio.requestMediaDataWhenReady(on: DispatchQueue(label: "audio")) {
    while audio.isReadyForMoreMediaData {
        guard let s = pcm.copyNextSampleBuffer() else {
            audio.markAsFinished()
            sound.leave()
            return
        }
        audio.append(s)
    }
}

func fill(_ to: UnsafeMutableRawPointer, _ n: Int) -> Bool {
    var got = 0
    while got < n {
        let r = read(0, to + got, n - got)
        if r <= 0 { return false }
        got += r
    }
    return true
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
// Working in sRGB keeps the blacks and the red exactly as the app drew them.
let ci = CIContext(options: [.workingColorSpace: space, .outputColorSpace: space])
let size = w * h * 4
let world = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 16)
let titles = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 16)
let bounds = CGRect(x: 0, y: 0, width: w, height: h)
let stills = args.count > 4 ? args[4...].compactMap { Double($0) } : []

func image(_ p: UnsafeMutableRawPointer) -> CIImage {
    CIImage(bitmapData: Data(bytesNoCopy: p, count: size, deallocator: .none), bytesPerRow: w * 4,
            size: bounds.size, format: .BGRA8, colorSpace: space)
}

var n: Int64 = 0
var zoom: Float = 1
while fill(&zoom, 4), fill(world, size), fill(titles, size) {
    autoreleasepool {
        var frame = image(world)
        if zoom > 1.001 {
            // Core Image's origin is bottom left: hold the top middle still.
            frame = frame.clampedToExtent().applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: zoom])
            let z = CGFloat(zoom)
            frame = frame.transformed(by: CGAffineTransform(translationX: CGFloat(w) * (1 - z) / 2, y: CGFloat(h) * (1 - z)))
        }
        let whole = image(titles).composited(over: frame).cropped(to: bounds)
        var buf: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pixels.pixelBufferPool!, &buf)
        ci.render(whole, to: buf!, bounds: bounds, colorSpace: space)
        for s in stills where Int64(s * Double(fps)) == n {
            try! ci.writePNGRepresentation(of: whole, to: URL(fileURLWithPath: "\(args[3])/\(String(format: "%05.2f", s)).png"), format: .RGBA8, colorSpace: space)
        }
        while !video.isReadyForMoreMediaData { usleep(1000) }
        if !pixels.append(buf!, withPresentationTime: CMTime(value: n, timescale: fps)) { fatalError("\(String(describing: writer.error))") }
    }
    n += 1
}
video.markAsFinished()
sound.wait()
let end = DispatchSemaphore(value: 0)
writer.finishWriting { end.signal() }
end.wait()
print("\(n) frames, \(writer.status == .completed ? "ok" : String(describing: writer.error))")
